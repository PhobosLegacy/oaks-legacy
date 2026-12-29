class Preferences {
  Preferences({this.revealUncaught = false, List<String>? trainerNames})
      : trainerNames = trainerNames ?? [];

  bool revealUncaught;
  List<String> trainerNames;

  Preferences.fromJson(Map<String, dynamic> json)
      : revealUncaught = json['reveal_uncaught'] ?? false,
        trainerNames = List<String>.from(json['trainer_names'] ?? const []);

  Map<String, dynamic> toJson() =>
      {'reveal_uncaught': revealUncaught, 'trainer_names': trainerNames};
}
