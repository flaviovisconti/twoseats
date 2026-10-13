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
import 'user_profile_screen.dart';
import '../services/user_service.dart';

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
  List<UserSummary> _people = [];
  final UserService _userService = UserService();

  // false = film e serie, true = persone
  bool _searchPeople = false;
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

    final people = _searchPeople;
    try {
      if (people) {
        final found = await _userService.search(query.trim());
        // Una risposta arrivata dopo che si è cambiato testo o modalità va ignorata
        if (!mounted || _searchController.text.trim() != query.trim() || _searchPeople != people) return;
        setState(() {
          _people = found;
          _isLoading = false;
        });
      } else {
        final results = await _movieService.searchMovies(query.trim());
        if (!mounted || _searchController.text.trim() != query.trim() || _searchPeople != people) return;
        setState(() {
          _results = results;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = friendlyError(e);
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
                hintText: _searchPeople ? "Username" : "Film o serie TV",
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
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text("Titoli"), icon: Icon(Icons.movie_outlined)),
                  ButtonSegment(value: true, label: Text("Persone"), icon: Icon(Icons.people_outline_rounded)),
                ],
                selected: {_searchPeople},
                showSelectedIcon: false,
                onSelectionChanged: (value) {
                  setState(() => _searchPeople = value.first);
                  _performSearch(_searchController.text);
                },
                style: SegmentedButton.styleFrom(
                  selectedBackgroundColor: AppColors.accent,
                  selectedForegroundColor: AppColors.onAccent,
                  side: const BorderSide(color: AppColors.line),
                ),
              ),
            ),
          ),
          Expanded(child: _searchPeople ? _buildPeople() : _buildBody()),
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

  Widget _buildPeople() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_errorMessage != null) {
      return Center(
        child: MessageState(
          icon: Icons.cloud_off_rounded,
          title: "Ricerca non riuscita",
          message: _errorMessage,
          actionLabel: "Riprova",
          onAction: () => _performSearch(_searchController.text),
          isError: true,
        ),
      );
    }
    if (!_hasSearched || _searchController.text.trim().length < 2) {
      return const Center(
        child: MessageState(
          icon: Icons.people_outline_rounded,
          title: "Trova persone",
          message: "Cerca uno username (almeno 2 lettere) per vedere il suo profilo e seguirlo.",
        ),
      );
    }
    if (_people.isEmpty) {
      return const Center(
        child: MessageState(icon: Icons.search_off_rounded, title: "Nessuna persona trovata"),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 16),
      itemCount: _people.length,
      itemBuilder: (context, index) {
        final person = _people[index];
        return ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          leading: UserAvatar(username: person.username, size: 40, userId: person.id, avatarVersion: person.avatarVersion),
          title: Text(
            person.username,
            style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w700),
          ),
          subtitle: person.followedByMe
              ? const Text("Lo segui", style: TextStyle(color: AppColors.accent))
              : null,
          trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textFaint),
          onTap: () async {
            FocusScope.of(context).unfocus();
            await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => UserProfileScreen(userId: person.id, initialUsername: person.username),
              ),
            );
            // Al ritorno potrebbe averlo seguito o smesso di seguire
            if (mounted) _performSearch(_searchController.text);
          },
        );
      },
    );
  }
}
