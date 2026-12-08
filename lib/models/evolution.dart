class Evolution {
  Evolution(
      {required this.to,
      required this.method,
      this.fromTag,
      this.toTag,
      this.forms = const {}});

  /// National dex number of the evolved species, e.g. "0002".
  final String to;
  final String method;

  /// Regional tag ("Alolan", "Galarian", ...) when only that form evolves.
  final String? fromTag;

  /// Regional tag of the form it evolves into, when not the default form.
  final String? toTag;

  /// Form name on this species mapped to the form name it evolves into, for
  /// lines whose forms are named differently on each side, e.g.
  /// "Counterfeit Form" -> "Unremarkable Form".
  final Map<String, String> forms;

  Evolution.fromJson(Map<String, dynamic> json)
      : to = json['to'],
        method = json['method'] ?? '',
        fromTag = json['fromTag'],
        toTag = json['toTag'],
        forms = Map<String, String>.from(json['forms'] ?? {});

  Map<String, dynamic> toJson() {
    return {
      'to': to,
      'method': method,
      if (fromTag != null) 'fromTag': fromTag,
      if (toTag != null) 'toTag': toTag,
      if (forms.isNotEmpty) 'forms': forms,
    };
  }
}
