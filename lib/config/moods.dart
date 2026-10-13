import 'package:flutter/material.dart';

// "Che serata è?": il backend traduce ogni umore in un gruppo di generi
class Mood {
  final String key;
  final String label;
  final IconData icon;

  const Mood(this.key, this.label, this.icon);
}

const List<Mood> appMoods = [
  Mood("leggero", "Leggero", Icons.sentiment_very_satisfied_outlined),
  Mood("risate", "Da ridere", Icons.emoji_emotions_outlined),
  Mood("romantico", "Romantico", Icons.favorite_border_rounded),
  Mood("commovente", "Da piangere", Icons.water_drop_outlined),
  Mood("horror", "Horror", Icons.dark_mode_outlined),
  Mood("tensione", "Tensione", Icons.bolt_outlined),
  Mood("giallo", "Giallo", Icons.search_rounded),
  Mood("cervellotico", "Cervellotico", Icons.psychology_outlined),
  Mood("adrenalina", "Adrenalina", Icons.local_fire_department_outlined),
  Mood("fantastico", "Altri mondi", Icons.rocket_launch_outlined),
  Mood("famiglia", "In famiglia", Icons.family_restroom_rounded),
  Mood("storia", "Storie vere e guerra", Icons.history_edu_outlined),
  Mood("documentario", "Documentari", Icons.public_rounded),
];

// Quanto tempo c'è: durata massima in minuti (null = qualsiasi).
// Per le serie TMDB filtra sulla durata di un episodio
class TimeOption {
  final int? minutes;
  final String label;

  const TimeOption(this.minutes, this.label);
}

const List<TimeOption> movieTimes = [
  TimeOption(null, "Qualsiasi"),
  TimeOption(100, "Fino a 1 h 40"),
  TimeOption(120, "Fino a 2 h"),
  TimeOption(150, "Fino a 2 h 30"),
];

const List<TimeOption> episodeTimes = [
  TimeOption(null, "Qualsiasi"),
  TimeOption(30, "Episodi da 30 min"),
  TimeOption(50, "Episodi fino a 50 min"),
];

// Voto TMDB minimo per "Sorprendimi" (null = qualsiasi)
class RatingOption {
  final double? min;
  final String label;

  const RatingOption(this.min, this.label);
}

const List<RatingOption> ratingOptions = [
  RatingOption(null, "Mi va bene tutto"),
  RatingOption(6.5, "Piaciuto ai più"),
  RatingOption(7.5, "Molto amato"),
  RatingOption(8.0, "Solo capolavori"),
];

// Periodo di uscita per "Sorprendimi": il backend lo traduce in anni
class EraOption {
  final String? key;
  final String label;

  const EraOption(this.key, this.label);
}

const List<EraOption> eraOptions = [
  EraOption(null, "Di ogni epoca"),
  EraOption("classici", "Classici (fino al 1989)"),
  EraOption("90-2000", "Dal 1990 al 2009"),
  EraOption("recenti", "Dal 2010 a oggi"),
  EraOption("nuovi", "Uscite recenti"),
];
