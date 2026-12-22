class LocalPlayer {
  const LocalPlayer({
    required this.uid,
    required this.isGuest,
    this.displayName,
    this.email,
  });

  final String uid;
  final bool isGuest;
  final String? displayName;
  final String? email;

  LocalPlayer withNickname(String? name) =>
      LocalPlayer(uid: uid, isGuest: isGuest, displayName: name, email: email);
}
