/// Parts of the app the backend can switch off.
class Flags {
  const Flags({this.news = true, this.contact = true, this.export = true, this.screenshot = false});

  final bool news;
  final bool contact;
  final bool export;

  /// Not offered yet.
  final bool screenshot;

  Flags.fromJson(Map<String, dynamic> json)
      : news = json['news'] ?? true,
        contact = json['contact'] ?? true,
        export = json['export'] ?? true,
        screenshot = json['screenshot'] ?? false;
}
