/// One way for one form to evolve into another. A pair of forms can have
/// several, e.g. one per game.
class Evolution {
  const Evolution({required this.from, required this.to, required this.method});

  /// Form slugs, matching [Pokemon.ref].
  final String from;
  final String to;
  final String method;

  Evolution.fromCatalog(Map<String, dynamic> json)
      : from = json['from'],
        to = json['to'],
        method = json['method'];
}
