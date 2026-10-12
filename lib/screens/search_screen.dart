import 'dart:async';
import 'package:flutter/material.dart';
import '../models/movie.dart';
import '../services/movie_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ui/common.dart';
import '../widgets/ui/poster_image.dart';
import '../widgets/ui/pressable.dart';
import '../widgets/ui/skeleton.dart';
import 'movie_details_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _searchController = TextEditingController();
  final MovieService _movieService = MovieService();

  Timer? _debounce;
  List<Movie> _results = [];
  bool _isLoading = false;
  bool _hasSearched = false;
  String? _errorMessage;

  void _onSearchChanged(String query) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();

    _debounce = Timer(const Duration(milliseconds: 500), () {
      _performSearch(query);
    });
  }

  Future<void> _performSearch(String query) async {
    if (query.trim().isEmpty) {
      setState(() {
        _results = [];
        _hasSearched = false;
        _isLoading = false;
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _hasSearched = true;
      _errorMessage = null;
    });

    try {
      final results = await _movieService.searchMovies(query.trim());
      if (!mounted) return;
      setState(() {
        _results = results;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Cerca")),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: TextField(
              controller: _searchController,
              onChanged: (value) {
                setState(() {}); // aggiorna il pulsante per cancellare
                _onSearchChanged(value);
              },
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: "Film o serie TV",
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: "Cancella",
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _searchController.clear();
                          _performSearch("");
                        },
                      ),
              ),
            ),
          ),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return ListView.builder(
        physics: const NeverScrollableScrollPhysics(),
        itemCount: 6,
        itemBuilder: (_, __) => const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              Skeleton(width: 48, height: 72, radius: AppRadius.poster),
              SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Skeleton(width: 180, height: 14),
                    SizedBox(height: 8),
                    Skeleton(width: 48, height: 12),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: MessageState(
          icon: Icons.cloud_off_rounded,
          title: "Ricerca non riuscita",
          message: "Controlla la connessione e riprova.",
          actionLabel: "Riprova",
          onAction: () => _performSearch(_searchController.text),
          isError: true,
        ),
      );
    }

    if (!_hasSearched) {
      return const Center(
        child: MessageState(
          icon: Icons.movie_filter_outlined,
          title: "Cosa hai visto?",
          message:
              "Cerca un film o una serie per aprire la scheda, leggere le recensioni e registrarlo nel tuo diario.",
        ),
      );
    }

    if (_results.isEmpty) {
      return Center(
        child: MessageState(
          icon: Icons.search_off_rounded,
          title: "Nessun titolo trovato",
          message:
              "Nessun risultato per \"${_searchController.text.trim()}\". Prova con il titolo originale.",
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 16),
      itemCount: _results.length,
      itemBuilder: (context, index) {
        final movie = _results[index];
        final meta = [movie.typeLabel, if (movie.year.isNotEmpty) movie.year]
            .join(" · ");

        return Pressable(
          onTap: () {
            FocusScope.of(context).unfocus();
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => MovieDetailsScreen(movie: movie),
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                PosterImage(
                  posterPath: movie.posterPath,
                  title: movie.title,
                  width: 48,
                  height: 72,
                  size: "w154",
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        movie.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      ...[
                        const SizedBox(height: 4),
                        Text(
                          meta,
                          style: const TextStyle(
                            color: AppColors.textFaint,
                            fontFeatures: AppText.tabular,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded,
                    color: AppColors.textFaint),
              ],
            ),
          ),
        );
      },
    );
  }
}
