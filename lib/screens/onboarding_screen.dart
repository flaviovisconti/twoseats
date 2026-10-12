import 'dart:async';
import 'package:flutter/material.dart';
import '../models/movie.dart';
import '../services/movie_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ui/poster_image.dart';
import 'main_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentStep = 0;

  final List<String> _genres = [
    "Azione",
    "Commedia",
    "Drammatico",
    "Animazione",
    "Horror",
    "Fantascienza",
    "Thriller",
    "Romantico",
    "Documentario",
    "Fantasy",
  ];
  final Set<String> _selectedGenres = {};

  final TextEditingController _searchController = TextEditingController();
  final MovieService _movieService = MovieService();
  Timer? _debounce;
  bool _isSearching = false;
  List<Movie> _searchResults = [];
  final Map<String, bool?> _ratings = {}; // true = mi piace, false = no

  // Ricerca vera su TMDB, con una piccola attesa mentre si scrive
  void _search(String query) {
    _debounce?.cancel();
    if (query.trim().isEmpty) {
      setState(() {
        _searchResults = [];
        _isSearching = false;
      });
      return;
    }
    setState(() => _isSearching = true);
    _debounce = Timer(const Duration(milliseconds: 400), () async {
      final results = await _movieService.searchMovies(query.trim());
      if (!mounted) return;
      setState(() {
        _searchResults = results.take(8).toList();
        _isSearching = false;
      });
    });
  }

  void _nextStep() {
    _pageController.nextPage(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
    setState(() => _currentStep = 1);
  }

  void _completeProfile() {
    debugPrint("Generi selezionati: $_selectedGenres");
    debugPrint("Valutazioni: $_ratings");

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const MainScreen()),
    );
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _pageController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
              child: Row(
                children: [
                  _buildStepBar(0),
                  const SizedBox(width: 6),
                  _buildStepBar(1),
                  const SizedBox(width: 12),
                  Text(
                    "${_currentStep + 1} di 2",
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontWeight: FontWeight.w600,
                      fontFeatures: AppText.tabular,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  _buildGenreStep(),
                  _buildRatingStep(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepBar(int step) {
    return Expanded(
      child: AnimatedContainer(
        duration: AppMotion.of(context, AppMotion.fast),
        curve: AppMotion.easeOut,
        height: 4,
        decoration: BoxDecoration(
          color: step <= _currentStep
              ? AppColors.accent
              : AppColors.surfaceHighest,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    );
  }

  Widget _buildGenreStep() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 28),
          Text("Cosa ti piace guardare?", style: AppText.display(32)),
          const SizedBox(height: 8),
          const Text(
            "Scegli uno o più generi. Potrai cambiarli quando vuoi.",
            style: TextStyle(color: AppColors.textMuted, fontSize: 16),
          ),
          const SizedBox(height: 28),
          Expanded(
            child: SingleChildScrollView(
              child: Wrap(
                spacing: 10,
                runSpacing: 10,
                children: _genres.map((genre) {
                  final bool selected = _selectedGenres.contains(genre);
                  return FilterChip(
                    label: Text(genre),
                    selected: selected,
                    showCheckmark: false,
                    labelStyle: TextStyle(
                      color: selected ? AppColors.onAccent : AppColors.textBody,
                      fontWeight: FontWeight.w700,
                    ),
                    side: BorderSide(
                      color: selected ? AppColors.accent : AppColors.line,
                    ),
                    onSelected: (value) {
                      setState(() {
                        if (value) {
                          _selectedGenres.add(genre);
                        } else {
                          _selectedGenres.remove(genre);
                        }
                      });
                    },
                  );
                }).toList(),
              ),
            ),
          ),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _selectedGenres.isNotEmpty ? _nextStep : null,
              child: const Text("Continua"),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildRatingStep() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 28),
          Text("Hai già visto questi film?", style: AppText.display(32)),
          const SizedBox(height: 8),
          const Text(
            "Cerca qualche titolo e dicci se ti è piaciuto.",
            style: TextStyle(color: AppColors.textMuted, fontSize: 16),
          ),
          const SizedBox(height: 24),
          TextField(
            controller: _searchController,
            onChanged: _search,
            textInputAction: TextInputAction.search,
            decoration: const InputDecoration(
              hintText: "Titolo del film",
              prefixIcon: Icon(Icons.search_rounded),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _isSearching
                ? const Center(child: CircularProgressIndicator())
                : _searchResults.isEmpty
                    ? Center(
                        child: Text(
                          _searchController.text.trim().isEmpty
                              ? "Puoi anche saltare questo passaggio."
                              : "Nessun film trovato.",
                          style: const TextStyle(color: AppColors.textFaint),
                        ),
                      )
                    : ListView.builder(
                        itemCount: _searchResults.length,
                        itemBuilder: (context, index) {
                          final movie = _searchResults[index];
                          final bool? rating = _ratings[movie.id];

                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              children: [
                                PosterImage(
                                  posterPath: movie.posterPath,
                                  title: movie.title,
                                  width: 40,
                                  height: 60,
                                  size: "w92",
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Text(
                                    movie.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppColors.textPrimary,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  tooltip: "Mi è piaciuto",
                                  isSelected: rating == true,
                                  icon: const Icon(Icons.thumb_up_outlined),
                                  selectedIcon: const Icon(
                                    Icons.thumb_up_rounded,
                                    color: AppColors.accent,
                                  ),
                                  onPressed: () {
                                    setState(() => _ratings[movie.id] = true);
                                  },
                                ),
                                IconButton(
                                  tooltip: "Non mi è piaciuto",
                                  isSelected: rating == false,
                                  icon: const Icon(Icons.thumb_down_outlined),
                                  selectedIcon: const Icon(
                                    Icons.thumb_down_rounded,
                                    color: AppColors.textPrimary,
                                  ),
                                  onPressed: () {
                                    setState(() => _ratings[movie.id] = false);
                                  },
                                ),
                              ],
                            ),
                          );
                        },
                      ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _completeProfile,
              child: const Text("Inizia"),
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
