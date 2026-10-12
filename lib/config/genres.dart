// Generi proposti nell'onboarding e nelle preferenze, con il loro id TMDB (film).
// Per le serie il backend li traduce nei generi TV equivalenti.
class AppGenre {
  final int id;
  final String name;

  const AppGenre(this.id, this.name);
}

const List<AppGenre> appGenres = [
  AppGenre(28, "Azione"),
  AppGenre(35, "Commedia"),
  AppGenre(18, "Drammatico"),
  AppGenre(16, "Animazione"),
  AppGenre(27, "Horror"),
  AppGenre(878, "Fantascienza"),
  AppGenre(53, "Thriller"),
  AppGenre(10749, "Romantico"),
  AppGenre(99, "Documentario"),
  AppGenre(14, "Fantasy"),
  AppGenre(80, "Crime"),
  AppGenre(9648, "Mistero"),
];
