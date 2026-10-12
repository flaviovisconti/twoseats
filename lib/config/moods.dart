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
  Mood("commovente", "Da piangere", Icons.water_drop_outlined),
  Mood("tensione", "Tensione", Icons.bolt_outlined),
  Mood("cervellotico", "Cervellotico", Icons.psychology_outlined),
  Mood("adrenalina", "Adrenalina", Icons.local_fire_department_outlined),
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
