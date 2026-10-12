import 'dart:async';
import 'package:flutter/material.dart';
import '../config/genres.dart';
import '../models/movie.dart';
import '../services/user_service.dart';
import '../widgets/ui/common.dart';
import '../services/movie_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ui/poster_image.dart';
import '../widgets/ui/subscription_picker.dart';
import 'main_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentStep = 0;

  final Set<int> _selectedGenres = {};
  Set<int> _subscriptions = {};

  final TextEditingController _searchController = TextEditingController();
  final MovieService _movieService = MovieService();
  Timer? _debounce;
  bool _isSearching = false;
  List<Movie> _searchResults = [];
  final Map<String, bool?> _ratings = {}; // "movie:123" -> true = mi piace, false = no
  bool _saving = false;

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
    setState(() => _currentStep++);
  }

  // Salva generi e titoli scelti: servono ai consigli finché ci sono pochi voti.
  // Se il salvataggio non riesce si entra comunque: si possono cambiare dal profilo
  Future<void> _completeProfile() async {
    setState(() => _saving = true);
    try {
      await UserService().savePreferences(
        genreIds: _selectedGenres.toList(),
        providerIds: _subscriptions.toList(),
        liked: _ratings.entries.where((e) => e.value == true).map((e) => e.key).toList(),
        disliked: _ratings.entries.where((e) => e.value == false).map((e) => e.key).toList(),
      );
    } catch (_) {
      // Preferenze non salvate: non blocco l'ingresso
    }
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const MainScreen()),
      (route) => false,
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
                  const SizedBox(width: 6),
                  _buildStepBar(2),
                  const SizedBox(width: 12),
                  Text(
                    "${_currentStep + 1} di 3",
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
                  _buildSubscriptionStep(),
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
                children: appGenres.map((genre) {
                  final bool selected = _selectedGenres.contains(genre.id);
                  return FilterChip(
                    label: Text(genre.name),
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
                          _selectedGenres.add(genre.id);
                        } else {
                          _selectedGenres.remove(genre.id);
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

  Widget _buildSubscriptionStep() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 28),
          Text("Dove guardi?", style: AppText.display(32)),
          const SizedBox(height: 8),
          const Text(
            "Tocca le piattaforme a cui sei abbonato: ti mostriamo prima quello che puoi "
            "guardare senza pagare altro.",
            style: TextStyle(color: AppColors.textMuted, fontSize: 16, height: 1.4),
          ),
          const SizedBox(height: 24),
          Expanded(
            child: SingleChildScrollView(
              child: SubscriptionPicker(
                selected: _subscriptions,
                onChanged: (next) => setState(() => _subscriptions = next),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _nextStep,
              child: Text(_subscriptions.isEmpty ? "Salta" : "Continua"),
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
                          final bool? rating = _ratings["${movie.mediaType}:${movie.id}"];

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
                                    setState(() => _ratings["${movie.mediaType}:${movie.id}"] = true);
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
                                    setState(() => _ratings["${movie.mediaType}:${movie.id}"] = false);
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
            child: LoadingFilledButton(
              label: "Inizia",
              isLoading: _saving,
              onPressed: _completeProfile,
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
