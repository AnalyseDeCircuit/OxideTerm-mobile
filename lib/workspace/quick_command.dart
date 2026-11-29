class QuickCommand {
  const QuickCommand({
    required this.id,
    required this.name,
    required this.body,
    this.hostId,
    this.favorite = false,
  });

  final String id, name, body;
  final String? hostId;
  final bool favorite;

  // Paste into a live terminal must not contain Enter or other control input.
  static bool canInsert(String text) =>
      text.trim().isNotEmpty &&
      !text.runes.any(
        (rune) =>
            rune < 0x20 ||
            (rune >= 0x7f && rune <= 0x9f) ||
            rune == 0x2028 ||
            rune == 0x2029,
      );

  bool appliesTo(String id) => hostId == null || hostId == id;

  QuickCommand withFavorite(bool value) => QuickCommand(
    id: id,
    name: name,
    body: body,
    hostId: hostId,
    favorite: value,
  );

  factory QuickCommand.fromJson(Map<String, dynamic> json) => QuickCommand(
    id: json['id'] as String,
    name: json['name'] as String,
    body: json['body'] as String,
    hostId: json['hostId'] as String?,
    favorite: json['favorite'] == true,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'body': body,
    'hostId': hostId,
    'favorite': favorite,
  };
}
