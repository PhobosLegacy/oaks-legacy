import 'package:flutter/material.dart';
import 'package:oaks_legacy/constants.dart';
import 'package:oaks_legacy/data/catalog.dart';
import 'package:oaks_legacy/models/enums.dart';
import 'package:oaks_legacy/models/item.dart';
import 'package:oaks_legacy/models/pokemon.dart';

extension Extensions3 on CaptureMethod {
  String getMethodName() {
    switch (this) {
      case CaptureMethod.egg:
        return 'Egg';
      case CaptureMethod.raid:
        return 'Raid';
      case CaptureMethod.trade:
        return 'Trade';
      case CaptureMethod.wild:
        return 'Wild';
      case CaptureMethod.event:
        return 'Event';
      default:
        return 'Unknown';
    }
  }

  String getMethodIcon() => Catalog.current.image('methods/$name');
}

extension Extensions2 on PokemonAttributes {
  String getAttributeName() {
    switch (this) {
      case PokemonAttributes.isAlpha:
        return 'Alpha';
      case PokemonAttributes.isShiny:
        return 'Shiny';
      case PokemonAttributes.hasCostume:
        return 'Costume';
    }
  }
}

extension Extensions on PokeballType {
  String getImagePath() => Catalog.current.ballImage(this);

  String getBallName() {
    switch (this) {
      case PokeballType.pokeball:
        return "Pokeball";
      case PokeballType.greatBall:
        return "Great Ball";
      case PokeballType.ultraBall:
        return "Ultra Ball";
      case PokeballType.masterBall:
        return "Master Ball";
      case PokeballType.premierball:
        return "Premier Ball";
      case PokeballType.duskball:
        return "Dusk Ball";
      case PokeballType.quickball:
        return "Quick Ball";
      case PokeballType.luxuryball:
        return "Luxury Ball";
      case PokeballType.repeatball:
        return "Repeat Ball";
      case PokeballType.timerball:
        return "Timer Ball";
      case PokeballType.netball:
        return "Net Ball";
      case PokeballType.nestball:
        return "Nest Ball";
      case PokeballType.diveball:
        return "Dive Ball";
      case PokeballType.heavyball:
        return "Heavy Ball";
      case PokeballType.levelball:
        return "Level Ball";
      case PokeballType.loveball:
        return "Love Ball";
      case PokeballType.moonball:
        return "Moon Ball";
      case PokeballType.lureball:
        return "Lure Ball";
      case PokeballType.dreamball:
        return "Dream Ball";
      case PokeballType.healball:
        return "Heal Ball";
      case PokeballType.friendball:
        return "Friend Ball";
      case PokeballType.fastball:
        return "Fast Ball";
      case PokeballType.sportball:
        return "Sport Ball";
      case PokeballType.safariball:
        return "Safari Ball";
      case PokeballType.beastball:
        return "Beast Ball";
      case PokeballType.hisuipokeball:
        return "Hisui Pokeball";
      case PokeballType.hisuigreatball:
        return "Hisui Great Ball";
      case PokeballType.hisuiultraball:
        return "Hisui Ultra Ball";
      case PokeballType.hisuifeatherball:
        return "Hisui Feather Ball";
      case PokeballType.hisuiwingball:
        return "Hisui Wing Ball";
      case PokeballType.hisuijetball:
        return "Hisui Jet Ball";
      case PokeballType.hisuiheavyball:
        return "Hisui Heavy Ball";
      case PokeballType.hisuileadenball:
        return "Hisui Leaden Ball";
      case PokeballType.hisuigigatonball:
        return "Hisui Gigaton Ball";
      case PokeballType.originball:
        return "Origin Ball";
      case PokeballType.strangeball:
        return "Strange Ball";
      case PokeballType.parkball:
        return "Park Ball";
      case PokeballType.cherishball:
        return "Cherish Ball";
      default:
        return "Unknown";
    }
  }
}

extension PokemonGenderExtensions on PokemonGender {
  Icon getIcon() {
    switch (this) {
      case PokemonGender.female:
      case PokemonGender.femaleOnly:
        return const Icon(
          Icons.female,
          color: Colors.redAccent,
        );
      case PokemonGender.male:
      case PokemonGender.maleOnly:
        return const Icon(
          Icons.male,
          color: Colors.blueAccent,
        );
      case PokemonGender.genderless:
        return const Icon(
          Icons.close,
          color: Colors.white,
        );
      case PokemonGender.undefinied:
        return const Icon(
          Icons.question_mark,
          color: Colors.white,
        );
    }
  }

  String getSingleLetter() {
    switch (this) {
      case PokemonGender.female:
        return "F";
      case PokemonGender.male:
        return "M";
      default:
        return "";
    }
  }
}

extension ItemExtensions on Item {
  List<dynamic> allAbilities() {
    Pokemon dexMon =
        kPokedex.firstWhere((element) => element.number == natDexNumber);
    List<dynamic> list = [];
    list.addAll(dexMon.abilities);
    if (dexMon.hiddenAbility != "") list.add(dexMon.hiddenAbility);
    // list.insert(0, kValueNotFound);
    list.add(kValueNotFound);
    return list;
  }
}
