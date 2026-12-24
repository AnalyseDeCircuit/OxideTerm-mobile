import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

import '../design/app_palette.dart';
import '../design/components.dart';
import '../design/page_parts.dart';
import '../l10n/generated/app_localizations.dart';
import '../protocols/ble_client.dart';
import '../workspace/ble_profile.dart';
import '../workspace/workspace.dart';
import 'groups_page.dart';

class BleEditor extends StatefulWidget {
  const BleEditor({
    super.key,
    required this.workspace,
    required this.palette,
    this.profile,
    this.onConnect,
    this.protocolSwitcher,
  });

  final Workspace workspace;
  final AppPalette palette;
  final BleProfile? profile;
  final void Function(BleProfile profile)? onConnect;
  final Widget? protocolSwitcher;

  @override
  State<BleEditor> createState() => _BleEditorState();
}

class _BleEditorState extends State<BleEditor> {
  late final _id = widget.profile?.id ?? const Uuid().v4();
  final _name = TextEditingController();
  final _newGroup = TextEditingController();
  final _newGroupFocus = FocusNode();
  final _mtu = TextEditingController();
  final _scanner = BleScanner();
  StreamSubscription<BleDeviceInfo>? _scanSub;
  Timer? _scanTimer;
  Timer? _deviceRefreshTimer;
  final Map<String, BleDeviceInfo> _devices = {};
  final ValueNotifier<List<BleDeviceInfo>> _deviceList = ValueNotifier(
    const [],
  );
  String _deviceId = '';
  String _deviceName = '';
  String _serviceUuid = '';
  List<BleGattServiceInfo>? _services;
  String? _group;
  String? _groupError;
  bool _creatingGroup = false;
  bool _creatingGroupPending = false;
  BleLineEnding _inputEnding = BleLineEnding.none;
  BleLineEnding _outputEnding = BleLineEnding.none;
  BleEncoding _encoding = BleEncoding.utf8;
  BleBackspaceSequence _backspace = BleBackspaceSequence.delete;
  BleDeleteSequence _delete = BleDeleteSequence.csi3Tilde;
  bool _localEcho = false;
  bool _writeWithoutResponse = true;
  bool _scanning = false;
  bool _scanStarting = false;
  bool _inspecting = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.profile;
    if (existing != null) {
      _name.text = existing.name;
      _deviceId = existing.deviceId;
      _deviceName = existing.deviceName;
      _serviceUuid = existing.normalizedServiceUuid;
      _group = existing.groupId;
      _inputEnding = existing.inputLineEnding;
      _outputEnding = existing.outputLineEnding;
      _encoding = existing.encoding;
      _backspace = existing.backspaceSequence;
      _delete = existing.deleteSequence;
      _localEcho = existing.localEcho;
      _mtu.text = existing.mtu?.toString() ?? '';
      _writeWithoutResponse = existing.writeWithoutResponse;
    }
  }

  @override
  void dispose() {
    _scanTimer?.cancel();
    _deviceRefreshTimer?.cancel();
    _deviceList.dispose();
    unawaited(_scanSub?.cancel());
    unawaited(_scanner.dispose());
    _name.clear();
    _name.dispose();
    _newGroup.clear();
    _newGroup.dispose();
    _newGroupFocus.dispose();
    _mtu.clear();
    _mtu.dispose();
    super.dispose();
  }

  String _failureText(AppLocalizations s, BleFailure failure) =>
      switch (failure) {
        BleFailure.permissionDenied => s.blePermissionDenied,
        BleFailure.bluetoothOff => s.bleBluetoothOff,
        BleFailure.unsupported => s.bleBluetoothUnsupported,
        BleFailure.scanFailed => s.bleScanFailed,
        BleFailure.deviceNotFound => s.bleNotFound,
        BleFailure.connectFailed => s.bleConnectFailed,
        BleFailure.serviceInvalid => s.bleServiceInvalid,
        BleFailure.inspectFailed => s.bleServiceInspectFailed,
        BleFailure.writeFailed || BleFailure.disconnected => s.bleConnectFailed,
        BleFailure.deviceIdMismatch => s.bleDeviceMismatch,
      };

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void _flushDeviceList() {
    _deviceRefreshTimer?.cancel();
    _deviceRefreshTimer = null;
    if (!mounted) return;
    final devices = _devices.values.toList()
      ..sort((a, b) => (b.rssi ?? -999).compareTo(a.rssi ?? -999));
    _deviceList.value = devices;
  }

  void _onDevice(BleDeviceInfo device) {
    if (!mounted) return;
    final existing = _devices[device.id];
    _devices[device.id] = BleDeviceInfo(
      id: device.id,
      name: device.name.trim().isEmpty ? (existing?.name ?? '') : device.name,
      rssi: device.rssi,
      services: device.services.isEmpty
          ? (existing?.services ?? const [])
          : device.services,
    );
    _deviceRefreshTimer ??= Timer(
      const Duration(milliseconds: 150),
      _flushDeviceList,
    );
  }

  Future<void> _startScan() async {
    if (_scanning || _inspecting || _scanStarting) return;
    final s = AppLocalizations.of(context);
    _scanStarting = true;
    try {
      _scanSub ??= _scanner.devices.listen(
        _onDevice,
        onError: (Object error, StackTrace _) {
          if (!mounted) return;
          unawaited(_stopScan());
          _showError(
            error is BleException
                ? _failureText(s, error.failure)
                : s.bleScanFailed,
          );
        },
        onDone: () {
          if (mounted) unawaited(_stopScan());
        },
      );
      _deviceRefreshTimer?.cancel();
      _deviceRefreshTimer = null;
      _devices.clear();
      _deviceList.value = const [];
      await _scanner.start();
      if (!mounted) {
        await _scanner.stop();
        return;
      }
      // A configured-device tap can stop the pending start before it returns.
      final active = _scanner.scanning;
      setState(() => _scanning = active);
      _scanTimer?.cancel();
      _scanTimer = active
          ? Timer(const Duration(seconds: 15), () {
              if (mounted) unawaited(_stopScan());
            })
          : null;
    } on BleException catch (error) {
      if (!mounted) return;
      setState(() => _scanning = false);
      _showError(_failureText(s, error.failure));
    } catch (_) {
      if (!mounted) return;
      setState(() => _scanning = false);
      _showError(s.bleScanFailed);
    } finally {
      _scanStarting = false;
    }
  }

  Future<void> _stopScan() async {
    _scanTimer?.cancel();
    _scanTimer = null;
    if (_deviceRefreshTimer != null) {
      _flushDeviceList();
    }
    if (_scanning && mounted) setState(() => _scanning = false);
    await _scanner.stop();
  }

  Future<void> _selectDevice(BleDeviceInfo device) async {
    if (_inspecting) return;
    final s = AppLocalizations.of(context);
    await _stopScan();
    // A second tap can enter while stopScan is awaiting; only the first tap
    // proceeds so two inspections never overlap.
    if (!mounted || _inspecting) return;
    final deviceId = _deviceKey(device.id);
    final previousName = _deviceName;
    final previousService = _serviceUuid;
    final previousServices = _services;
    final sameDevice = _deviceKey(_deviceId) == deviceId;
    setState(() {
      _deviceId = deviceId;
      _deviceName = device.name.trim().isNotEmpty
          ? device.name
          : (sameDevice ? previousName : '');
      _serviceUuid = '';
      _services = null;
      _inspecting = true;
    });
    try {
      final services = await BleDiscovery.inspect(deviceId);
      if (!mounted || _deviceKey(_deviceId) != deviceId) return;
      final compatible = services
          .where((service) => service.hasNotify && service.hasWrite)
          .toList();
      final binding = widget.profile?.sourceDevice != null;
      final wanted = sameDevice && previousService.isNotEmpty
          ? previousService
          : widget.profile?.normalizedServiceUuid;
      final kept = compatible
          .where((service) => service.uuid == wanted)
          .firstOrNull;
      final preferred = compatible
          .where((service) => service.uuid == nordicUartServiceUuid)
          .firstOrNull;
      // A local binding must not silently switch the shared service to NUS.
      // Require an explicit choice if the peripheral lacks the synced service.
      final selected = sameDevice || binding
          ? kept
          : preferred ?? compatible.firstOrNull;
      setState(() {
        _services = compatible;
        _serviceUuid =
            selected?.uuid ?? (sameDevice && !binding ? previousService : '');
      });
      if (compatible.isEmpty || _serviceUuid.isEmpty) {
        _showError(s.bleServiceInvalid);
      }
    } on BleException catch (error) {
      if (mounted && _deviceKey(_deviceId) == deviceId) {
        _showError(_failureText(s, error.failure));
      }
    } catch (_) {
      if (mounted && _deviceKey(_deviceId) == deviceId) {
        _showError(s.bleServiceInspectFailed);
      }
    } finally {
      if (mounted && _deviceKey(_deviceId) == deviceId) {
        setState(() {
          if (_services == null && sameDevice) {
            _serviceUuid = previousService;
            _services = previousServices;
          }
          _inspecting = false;
        });
      }
    }
  }

  /// BLE ids are case-insensitive addresses (MAC or Apple UUID); the plugin
  /// canonicalises scanned ids to lower case, so local comparisons must too.
  String _deviceKey(String id) => id.trim().toLowerCase();

  BleProfile? _buildProfile(AppLocalizations s) {
    final deviceId = _deviceId.trim();
    if (deviceId.isEmpty) {
      _showError(s.bleDeviceRequired);
      return null;
    }
    if (!isBleDeviceIdForCurrentPlatform(deviceId)) {
      _showError(s.bleDeviceMismatch);
      return null;
    }
    final service = canonicalBleUuid(_serviceUuid);
    if (service == null) {
      _showError(s.bleServiceRequired);
      return null;
    }
    int? mtu;
    final mtuText = _mtu.text.trim();
    if (mtuText.isNotEmpty) {
      final parsed = int.tryParse(mtuText);
      if (parsed == null || parsed < 23 || parsed > 517) {
        _showError(s.bleMtuInvalid);
        return null;
      }
      mtu = parsed;
    }
    final fallback = _deviceName.trim().isEmpty ? deviceId : _deviceName.trim();
    final name = _name.text.trim().isEmpty ? fallback : _name.text.trim();
    return BleProfile(
      id: _id,
      name: name,
      deviceId: deviceId,
      sourceDevice: widget.profile?.sourceDevice,
      deviceName: _deviceName.trim(),
      serviceUuid: service,
      groupId: _group,
      inputLineEnding: _inputEnding,
      outputLineEnding: _outputEnding,
      encoding: _encoding,
      backspaceSequence: _backspace,
      deleteSequence: _delete,
      localEcho: _localEcho,
      mtu: mtu,
      writeWithoutResponse: _writeWithoutResponse,
    );
  }

  Future<void> _save({bool connect = false}) async {
    if (_saving) return;
    final s = AppLocalizations.of(context);
    final profile = _buildProfile(s);
    if (profile == null) return;
    setState(() => _saving = true);
    try {
      await widget.workspace.saveBleProfile(profile);
      if (!mounted) return;
      setState(() => _saving = false);
      Navigator.pop(context);
      if (connect) widget.onConnect?.call(profile);
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        _showError(s.saveFailed);
      }
    }
  }

  Future<void> _groups() async {
    final s = AppLocalizations.of(context);
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => GroupsPage(
          workspace: widget.workspace,
          palette: widget.palette,
          backLabel: s.newHost,
        ),
      ),
    );
    if (mounted) {
      setState(() {
        if (!widget.workspace.groups.any((g) => g.id == _group)) _group = null;
      });
    }
  }

  void _toggleNewGroup() {
    final next = !_creatingGroup;
    setState(() {
      _creatingGroup = next;
      if (!next) _groupError = null;
    });
    if (!next) {
      _newGroupFocus.unfocus();
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_creatingGroup) return;
      focusInlineField(_newGroupFocus);
    });
  }

  Future<void> _createGroup() async {
    if (_creatingGroupPending) return;
    final s = AppLocalizations.of(context);
    final name = _newGroup.text.trim();
    if (name.isEmpty || widget.workspace.groups.any((g) => g.name == name)) {
      setState(
        () => _groupError = name.isEmpty ? s.groupRequired : s.groupDuplicate,
      );
      return;
    }
    setState(() {
      _creatingGroupPending = true;
      _groupError = null;
    });
    try {
      await widget.workspace.addGroup(name);
      if (!mounted) return;
      setState(() {
        _group = widget.workspace.groups.last.id;
        _creatingGroup = false;
        _groupError = null;
        _newGroup.clear();
      });
    } catch (_) {
      if (mounted) setState(() => _groupError = s.saveFailed);
    } finally {
      if (mounted) setState(() => _creatingGroupPending = false);
    }
  }

  Widget _lineEndingChips(
    BleLineEnding current,
    ValueChanged<BleLineEnding> onChanged,
    AppPalette p,
    AppLocalizations s,
  ) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (final mode in BleLineEnding.values)
        GroupChip(
          switch (mode) {
            BleLineEnding.none => s.none,
            BleLineEnding.lf => 'LF',
            BleLineEnding.crlf => 'CRLF',
            BleLineEnding.cr => 'CR',
          },
          palette: p,
          selected: current == mode,
          onPressed: () => onChanged(mode),
        ),
    ],
  );

  Widget _settingBlock(String label, Widget child, AppPalette p) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: const TextStyle(fontSize: 14.5)),
        const SizedBox(height: 8),
        child,
      ],
    ),
  );

  Widget _scanSection(AppLocalizations s, AppPalette p) =>
      ValueListenableBuilder<List<BleDeviceInfo>>(
        valueListenable: _deviceList,
        builder: (context, scanned, _) {
          // The configured device joins the list even without a scan so its
          // identity stays visible; a real scan result with the same id
          // replaces it and brings the live RSSI along.
          final configuredKey = _deviceKey(_deviceId);
          final devices =
              _deviceId.isNotEmpty &&
                  scanned.every(
                    (device) => _deviceKey(device.id) != configuredKey,
                  )
              ? [
                  BleDeviceInfo(
                    id: _deviceId,
                    name: _deviceName,
                    services: const [],
                  ),
                  ...scanned,
                ]
              : scanned;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ActionButton(
                label: _scanning ? s.bleStopScan : s.bleScan,
                palette: p,
                height: 40,
                onPressed: _inspecting
                    ? null
                    : _scanning
                    ? _stopScan
                    : _startScan,
              ),
              // Scanning progress stays visible for as long as the scan runs,
              // even when a configured or already discovered row is listed.
              if (_scanning) ...[
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    s.bleScanning,
                    style: TextStyle(fontSize: 12.5, color: p.muted),
                  ),
                ),
              ],
              if (devices.isNotEmpty) ...[
                const SizedBox(height: 8),
                SurfaceGroup(
                  palette: p,
                  child: Column(
                    children: [
                      for (var i = 0; i < devices.length; i++) ...[
                        if (i > 0) Hairline(palette: p),
                        _deviceRow(devices[i], p),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      );

  Widget _deviceRow(BleDeviceInfo device, AppPalette p) {
    final selected = _deviceKey(_deviceId) == _deviceKey(device.id);
    final showServices = selected && _services != null && _services!.isNotEmpty;
    // A device id addressed by another platform cannot be inspected here:
    // the row stays inert and explains why.
    final compatible = isBleDeviceIdForCurrentPlatform(device.id);
    return InkWell(
      onTap: _inspecting || !compatible ? null : () => _selectDevice(device),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        device.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: selected
                              ? FontWeight.w600
                              : FontWeight.w500,
                          color: p.ink,
                        ),
                      ),
                      if (device.displayName != device.id)
                        Text(
                          device.id,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontFamily: monoFont(context),
                            color: p.muted,
                          ),
                        ),
                    ],
                  ),
                ),
                if (device.rssi != null) ...[
                  Text(
                    '${device.rssi} dBm',
                    style: TextStyle(fontSize: 12, color: p.muted),
                  ),
                  const SizedBox(width: 8),
                ],
                SizedBox(
                  width: 16,
                  child: selected
                      ? Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: DesignIcon('check', size: 15, color: p.accent),
                        )
                      : null,
                ),
              ],
            ),
            // Progress and results both live under the tapped row: the
            // reading hint while inspecting, service chips once available.
            if (!compatible) ...[
              const SizedBox(height: 8),
              Text(
                AppLocalizations.of(context).bleDeviceMismatch,
                style: TextStyle(fontSize: 12, color: p.colors['danger']),
              ),
            ],
            if (selected && _inspecting) ...[
              const SizedBox(height: 8),
              Text(
                AppLocalizations.of(context).bleInspecting,
                style: TextStyle(fontSize: 12, color: p.muted),
              ),
            ],
            if (showServices) ...[
              const SizedBox(height: 8),
              Text(
                AppLocalizations.of(context).bleServiceLabel,
                style: TextStyle(fontSize: 12, color: p.muted),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final service in _services!)
                    GroupChip(
                      _serviceLabel(service.uuid),
                      palette: p,
                      selected: _serviceUuid == service.uuid,
                      onPressed: () =>
                          setState(() => _serviceUuid = service.uuid),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppLocalizations.of(context);
    final p = widget.palette;
    return Scaffold(
      backgroundColor: p.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            PageHeader(
              title: widget.profile == null ? s.newHost : s.editHost,
              backLabel: s.hosts,
              palette: p,
              onBack: () => Navigator.pop(context),
              trailing: TextAction(
                s.save,
                palette: p,
                onPressed: _saving || _inspecting ? null : () => _save(),
              ),
            ),
            Expanded(
              child: WideContentFrame(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                  children: [
                    if (widget.protocolSwitcher != null) ...[
                      widget.protocolSwitcher!,
                      const SizedBox(height: 12),
                    ],
                    SurfaceGroup(
                      palette: p,
                      child: Column(
                        children: [
                          FieldRow(
                            label: s.name,
                            child: InlineField(
                              controller: _name,
                              label: s.name,
                              hint: _deviceName.isEmpty
                                  ? s.bleDeviceLabel
                                  : _deviceName,
                              palette: p,
                            ),
                          ),
                          Hairline(palette: p),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        s.group,
                                        style: const TextStyle(fontSize: 14.5),
                                      ),
                                    ),
                                    TextAction(
                                      s.hostGroups,
                                      palette: p,
                                      onPressed: _groups,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    GroupChip(
                                      s.ungrouped,
                                      palette: p,
                                      selected: _group == null,
                                      onPressed: () =>
                                          setState(() => _group = null),
                                    ),
                                    for (final g in widget.workspace.groups)
                                      GroupChip(
                                        g.name,
                                        palette: p,
                                        selected: _group == g.id,
                                        onPressed: () =>
                                            setState(() => _group = g.id),
                                      ),
                                    GroupChip(
                                      s.newGroup,
                                      palette: p,
                                      icon: 'plus',
                                      onPressed: _toggleNewGroup,
                                    ),
                                  ],
                                ),
                                if (_creatingGroup) ...[
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: InlineField(
                                          controller: _newGroup,
                                          focusNode: _newGroupFocus,
                                          label: s.newGroup,
                                          palette: p,
                                          align: TextAlign.start,
                                        ),
                                      ),
                                      ActionButton(
                                        label: s.create,
                                        palette: p,
                                        height: 34,
                                        onPressed: _creatingGroupPending
                                            ? null
                                            : _createGroup,
                                      ),
                                    ],
                                  ),
                                  if (_groupError != null)
                                    Text(
                                      _groupError!,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: p.colors['danger'],
                                      ),
                                    ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    _scanSection(s, p),
                    if (!_servicesInline &&
                        (_serviceUuid.isNotEmpty || _services != null)) ...[
                      const SizedBox(height: 12),
                      SectionLabel(s.bleServiceLabel, palette: p),
                      const SizedBox(height: 6),
                      SurfaceGroup(
                        palette: p,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          child: Text(
                            _serviceUuid.isNotEmpty
                                ? _serviceLabel(_serviceUuid)
                                : s.bleServiceInvalid,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontFamily: _serviceUuid.isNotEmpty
                                  ? monoFont(context)
                                  : null,
                              color: _serviceUuid.isNotEmpty ? p.ink : p.muted,
                            ),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    SectionLabel(s.bleTerminalBehavior, palette: p),
                    const SizedBox(height: 6),
                    SurfaceGroup(
                      palette: p,
                      child: Column(
                        children: [
                          _settingBlock(
                            s.telnetInputEnding,
                            _lineEndingChips(
                              _inputEnding,
                              (v) => setState(() => _inputEnding = v),
                              p,
                              s,
                            ),
                            p,
                          ),
                          Hairline(palette: p),
                          _settingBlock(
                            s.telnetOutputEnding,
                            _lineEndingChips(
                              _outputEnding,
                              (v) => setState(() => _outputEnding = v),
                              p,
                              s,
                            ),
                            p,
                          ),
                          Hairline(palette: p),
                          _settingBlock(
                            s.bleEncoding,
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final encoding in BleEncoding.values)
                                  GroupChip(
                                    encoding.label,
                                    palette: p,
                                    selected: _encoding == encoding,
                                    onPressed: () =>
                                        setState(() => _encoding = encoding),
                                  ),
                              ],
                            ),
                            p,
                          ),
                          Hairline(palette: p),
                          _settingBlock(
                            s.bleBackspaceKey,
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final sequence
                                    in BleBackspaceSequence.values)
                                  GroupChip(
                                    sequence.label,
                                    palette: p,
                                    selected: _backspace == sequence,
                                    onPressed: () =>
                                        setState(() => _backspace = sequence),
                                  ),
                              ],
                            ),
                            p,
                          ),
                          Hairline(palette: p),
                          _settingBlock(
                            s.bleDeleteKey,
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final sequence in BleDeleteSequence.values)
                                  GroupChip(
                                    sequence.label,
                                    palette: p,
                                    selected: _delete == sequence,
                                    onPressed: () =>
                                        setState(() => _delete = sequence),
                                  ),
                              ],
                            ),
                            p,
                          ),
                          Hairline(palette: p),
                          _settingBlock(
                            s.bleLocalEcho,
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                GroupChip(
                                  s.bleOn,
                                  palette: p,
                                  selected: _localEcho,
                                  onPressed: () =>
                                      setState(() => _localEcho = true),
                                ),
                                GroupChip(
                                  s.bleOff,
                                  palette: p,
                                  selected: !_localEcho,
                                  onPressed: () =>
                                      setState(() => _localEcho = false),
                                ),
                              ],
                            ),
                            p,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    SectionLabel(s.bleTransportOptions, palette: p),
                    const SizedBox(height: 6),
                    SurfaceGroup(
                      palette: p,
                      child: Column(
                        children: [
                          _settingBlock(
                            s.bleWriteWithoutResponse,
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                GroupChip(
                                  s.bleOn,
                                  palette: p,
                                  selected: _writeWithoutResponse,
                                  onPressed: () => setState(
                                    () => _writeWithoutResponse = true,
                                  ),
                                ),
                                GroupChip(
                                  s.bleOff,
                                  palette: p,
                                  selected: !_writeWithoutResponse,
                                  onPressed: () => setState(
                                    () => _writeWithoutResponse = false,
                                  ),
                                ),
                              ],
                            ),
                            p,
                          ),
                          Hairline(palette: p),
                          FieldRow(
                            label: s.bleMtu,
                            child: InlineField(
                              controller: _mtu,
                              label: s.bleMtu,
                              hint: '23',
                              palette: p,
                              mono: true,
                              keyboardType: TextInputType.number,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    ActionButton(
                      label: widget.onConnect != null ? s.connect : s.save,
                      palette: p,
                      primary: true,
                      onPressed: _saving || _inspecting
                          ? null
                          : () => _save(connect: widget.onConnect != null),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _serviceLabel(String uuid) => bleServiceDisplayName(uuid);

  /// The configured device always renders as a row (scan result or merged
  /// identity row), so available services always expand inline under it.
  /// The standalone service section below only covers pre-scan profiles:
  /// a single saved service label or the no-service hint.
  bool get _servicesInline => _services != null && _services!.isNotEmpty;
}
