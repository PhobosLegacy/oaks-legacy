import 'enums.dart';

/// One picture of a form. The catalog says what it shows; the file name
/// means nothing.
class Sprite {
  const Sprite(this.path,
      {this.shiny = false, this.gender = SpriteGender.both});

  final String path;
  final bool shiny;
  final SpriteGender gender;

  factory Sprite.fromCatalog(Map<String, dynamic> json) => Sprite(
        json['path'],
        shiny: json['shiny'] ?? false,
        gender: switch (json['gender']) {
          'male' => SpriteGender.male,
          'female' => SpriteGender.female,
          _ => SpriteGender.both,
        },
      );
}
