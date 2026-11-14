"""Loopback-only SSH integration fixture. Never imported or shipped by the app."""
import asyncio
import fcntl
import json
import os
from pathlib import Path
import secrets
import signal
import struct
import sys
import termios
import tempfile

import asyncssh


async def main():
    output = Path(sys.argv[1])
    secret = os.environ.get("SSH_TEST_PASSWORD") or secrets.token_urlsafe(24)
    output.parent.mkdir(parents=True, exist_ok=True)
    fixture = tempfile.TemporaryDirectory(prefix="sftp-fixture-", dir=output.parent)
    root = Path(fixture.name) / "sftp"
    root.mkdir()
    (root / "folder").mkdir()
    (root / "empty").mkdir()
    (root / "slow").mkdir()
    (root / "denied").mkdir()
    (root / "hello.txt").write_text("Hello SFTP\n中文文件\n", encoding="utf-8")
    (root / ".hidden").write_text("hidden\n", encoding="utf-8")
    (root / "folder" / "nested.txt").write_text("nested\n", encoding="utf-8")
    (root / "folder-link").symlink_to("folder")
    (root / "binary.bin").write_bytes(bytes(range(256)))
    (root / "large.bin").write_bytes(bytes(range(256)) * (32 * 1024))
    private_keys = []
    accepted_keys = []
    extra_public_key = Path(fixture.name) / "authorized-extra.pub"
    for index, algorithm in enumerate(["ssh-ed25519", "ssh-rsa", "ecdsa-sha2-nistp256", "ssh-ed25519"]):
        key = asyncssh.generate_private_key(algorithm)
        path = Path(fixture.name) / f"auth-key-{index}"
        key.write_private_key(path, passphrase=secret if index == 3 else None)
        path.chmod(0o600)
        accepted_keys.append(key.convert_to_public())
        private_keys.append({"path": str(path), "fingerprint": key.get_fingerprint(), "encrypted": index == 3})

    class FileServer(asyncssh.SFTPServer):
        async def scandir(self, path):
            if path.rstrip(b"/") == b"/denied":
                raise asyncssh.SFTPPermissionDenied("fixture permission denied")
            if path.rstrip(b"/") == b"/slow":
                await asyncio.sleep(0.2)
            async for entry in super().scandir(path):
                yield entry

        async def read(self, file_obj, offset, size):
            await asyncio.sleep(0.003)
            return super().read(file_obj, offset, size)

        async def write(self, file_obj, offset, data):
            await asyncio.sleep(0.003)
            return super().write(file_obj, offset, data)

    class Server(asyncssh.SSHServer):
        def begin_auth(self, username):
            self.username = username
            self.round = 0
            return True

        def password_auth_supported(self):
            return self.username != "keyboard"

        def validate_password(self, username, password):
            return username == "integration" and secrets.compare_digest(password, secret)

        def kbdint_auth_supported(self):
            return self.username == "keyboard"

        def public_key_auth_supported(self):
            return self.username == "key"

        def validate_public_key(self, username, key):
            if username != "key":
                return False
            if key in accepted_keys:
                return True
            if extra_public_key.exists():
                return key == asyncssh.read_public_key(extra_public_key)
            return False

        def get_kbdint_challenge(self, username, lang, submethods):
            return ("Authentication", "", "", [("Password", False)])

        def validate_kbdint_response(self, username, responses):
            if self.round == 0 and responses == [secret]:
                self.round = 1
                return ("Confirmation", "", "", [("Type yes", True)])
            return self.round == 1 and responses == ["yes"]

        def connection_requested(self, dest_host, dest_port, orig_host, orig_port):
            if dest_host != "127.0.0.1":
                raise asyncssh.ChannelOpenError(
                    asyncssh.OPEN_ADMINISTRATIVELY_PROHIBITED, "fixture forwarding denied"
                )
            return True

        def server_requested(self, listen_host, listen_port):
            return listen_host == "127.0.0.1"

    async def shell(process):
        if process.command == "fixture-drop-transport":
            process.channel.get_connection().abort()
            return
        master, slave = os.openpty()
        loop = asyncio.get_running_loop()
        width, height, _, _ = process.term_size
        fcntl.ioctl(slave, termios.TIOCSWINSZ, struct.pack("HHHH", height or 24, width or 80, 0, 0))
        env = {**os.environ, "TERM": process.term_type or "xterm-256color", "PS1": "$ "}
        def own_terminal():
            os.setsid()
            fcntl.ioctl(0, termios.TIOCSCTTY, 0)

        child = await asyncio.create_subprocess_exec(
            "/bin/sh", "-c", process.command or "exec /bin/sh -i",
            stdin=slave, stdout=slave, stderr=slave, env=env, preexec_fn=own_terminal,
        )
        os.close(slave)
        os.set_blocking(master, False)
        ended = asyncio.Event()

        def read_output():
            try:
                data = os.read(master, 65536)
                if data:
                    process.stdout.write(data)
                    return
            except BlockingIOError:
                return
            except OSError:
                pass
            loop.remove_reader(master)
            ended.set()

        async def read_input():
            while True:
                try:
                    data = await process.stdin.read(4096)
                    if not data:
                        break
                    remaining = memoryview(data)
                    # The nonblocking PTY can accept less than one SSH chunk.
                    while remaining:
                        try:
                            remaining = remaining[os.write(master, remaining):]
                        except BlockingIOError:
                            writable = loop.create_future()
                            loop.add_writer(master, lambda: not writable.done() and writable.set_result(None))
                            try:
                                await writable
                            finally:
                                loop.remove_writer(master)
                except asyncssh.TerminalSizeChanged as event:
                    fcntl.ioctl(master, termios.TIOCSWINSZ, struct.pack("HHHH", event.height, event.width, 0, 0))
                except (OSError, asyncssh.BreakReceived, asyncssh.SignalReceived):
                    break

        loop.add_reader(master, read_output)
        reader = asyncio.create_task(read_input())
        waiter = asyncio.create_task(child.wait())
        try:
            await asyncio.wait([reader, waiter], return_when=asyncio.FIRST_COMPLETED)
            if waiter.done():
                await ended.wait()
                process.exit(child.returncode)
        finally:
            reader.cancel()
            loop.remove_reader(master)
            os.close(master)
            if child.returncode is None:
                os.killpg(child.pid, signal.SIGTERM)
            await child.wait()

    server = await asyncssh.create_server(
        Server, "127.0.0.1", 0,
        server_host_keys=[asyncssh.generate_private_key("ssh-ed25519")],
        process_factory=shell,
        line_editor=False,
        encoding=None,
        sftp_factory=lambda channel: FileServer(channel, chroot=str(root)),
    )
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps({"port": server.get_port(), "username": "integration", "password": secret, "sftpRoot": str(root), "privateKeys": private_keys, "publicKeyFile": str(extra_public_key)}))
    output.chmod(0o600)
    print(f"Loopback SSH fixture ready on port {server.get_port()}", flush=True)
    try:
        await server.wait_closed()
    finally:
        output.unlink(missing_ok=True)
        fixture.cleanup()


try:
    asyncio.run(main())
except KeyboardInterrupt:
    pass
