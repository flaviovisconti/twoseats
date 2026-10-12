import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/movie.dart';
import '../models/year_recap.dart';
import '../providers/auth_provider.dart';
import '../services/social_service.dart';
import '../theme/app_theme.dart';
import '../widgets/share/recap_share_card.dart';
import '../widgets/share/share_preview_screen.dart';
import '../widgets/ui/common.dart';
import '../widgets/ui/poster_image.dart';
import '../widgets/ui/pressable.dart';
import '../widgets/ui/star_rating.dart';
import 'movie_details_screen.dart';

// "Il tuo 2026 al cinema": i numeri dell'anno, da scorrere e condividere
class YearRecapScreen extends StatefulWidget {
  final String userId;
  final int year;

  const YearRecapScreen({super.key, required this.userId, required this.year});

  @override
  State<YearRecapScreen> createState() => _YearRecapScreenState();
}

class _YearRecapScreenState extends State<YearRecapScreen> {
  late int _year = widget.year;
  late Future<YearRecap> _future = _load();

  Future<YearRecap> _load() => SocialService().getYearRecap(widget.userId, _year);

  bool get _isMine => context.read<AuthProvider>().user?["id"]?.toString() == widget.userId;

  void _changeYear(int delta) {
    setState(() {
      _year += delta;
      _future = _load();
    });
  }

  void _share(YearRecap recap) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SharePreviewScreen(
          card: RecapShareCard(recap: recap),
          fileName: "cinemapp-${recap.year}.png",
          imageUrls: [
            for (final t in recap.topRated.take(3))
              if (t.posterPath != null) "https://image.tmdb.org/t/p/w342${t.posterPath}",
          ],
          shareText: "Il mio ${recap.year} su Cinemapp",
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final thisYear = DateTime.now().year;

    return Scaffold(
      appBar: AppBar(
        title: const Text("Riepilogo"),
        actions: [
          IconButton(
            tooltip: "Anno precedente",
            icon: const Icon(Icons.chevron_left_rounded),
            onPressed: () => _changeYear(-1),
          ),
          Center(
            child: Text("$_year", style: AppText.display(17).copyWith(fontFeatures: AppText.tabular)),
          ),
          IconButton(
            tooltip: "Anno successivo",
            icon: const Icon(Icons.chevron_right_rounded),
            onPressed: _year >= thisYear ? null : () => _changeYear(1),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: FutureBuilder<YearRecap>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: MessageState(
                icon: Icons.cloud_off_rounded,
                title: "Riepilogo non disponibile",
                message: friendlyError(snapshot.error!),
                actionLabel: "Riprova",
                onAction: () => setState(() => _future = _load()),
                isError: true,
              ),
            );
          }
          final recap = snapshot.data!;
          if (recap.titles == 0) {
            return Center(
              child: MessageState(
                icon: Icons.event_busy_outlined,
                title: "Nessuna visione nel $_year",
                message: _isMine ? "Registra quello che guardi: qui troverai il tuo anno in numeri." : null,
              ),
            );
          }
          return _buildRecap(recap);
        },
      ),
    );
  }

  Widget _buildRecap(YearRecap recap) {
    final hours = recap.totalMinutes ~/ 60;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        Text(_isMine ? "Il tuo" : "Il ${recap.year} di ${recap.username}",
            style: AppText.display(24).copyWith(color: AppColors.textMuted)),
        if (_isMine)
          Text(
            "${recap.year}",
            style: AppText.display(88, weight: FontWeight.w800).copyWith(
              color: AppColors.accent,
              height: 1,
              fontFeatures: AppText.tabular,
            ),
          ),
        const SizedBox(height: 20),
        Row(
          children: [
            _Figure(value: "${recap.titles}", label: recap.titles == 1 ? "visione" : "visioni"),
            _Figure(value: "${recap.films}", label: recap.films == 1 ? "film" : "film diversi"),
            _Figure(value: "${recap.series}", label: "serie TV"),
          ],
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            _Figure(value: hours > 0 ? "$hours h" : "-", label: "di film"),
            _Figure(
              value: recap.averageRating == null ? "-" : formatRating(recap.averageRating!),
              label: "voto medio",
            ),
            _Figure(value: "${recap.reviews}", label: recap.reviews == 1 ? "recensione" : "recensioni"),
          ],
        ),
        const SizedBox(height: 28),
        if (recap.busiestMonth != null)
          _Fact(
            icon: Icons.calendar_month_outlined,
            title: "Il mese più cinefilo",
            value: "${recap.busiestMonth}, con ${recap.busiestMonthCount} "
                "${recap.busiestMonthCount == 1 ? "visione" : "visioni"}",
          ),
        if (recap.topGenres.isNotEmpty)
          _Fact(
            icon: Icons.local_movies_outlined,
            title: "I generi dell'anno",
            value: recap.topGenres.map((g) => g.name).join(", "),
          ),
        if (recap.topDirector != null)
          _Fact(
            icon: Icons.videocam_outlined,
            title: "Il regista più visto",
            value: "${recap.topDirector!.name} (${recap.topDirector!.count} film)",
          ),
        if (recap.fromMatch > 0)
          _Fact(
            icon: Icons.groups_2_outlined,
            title: "Scelti insieme nel Match",
            value: recap.fromMatch == 1 ? "1 titolo" : "${recap.fromMatch} titoli",
          ),
        if (recap.first != null)
          _Fact(
            icon: Icons.flag_outlined,
            title: "La prima visione dell'anno",
            value: recap.first!.title,
          ),
        if (recap.topRated.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text("I voti più alti", style: AppText.display(20)),
          const SizedBox(height: 14),
          SizedBox(
            height: 210,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: recap.topRated.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (context, i) => _TopTile(title: recap.topRated[i]),
            ),
          ),
        ],
        if (_isMine) ...[
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: () => _share(recap),
            icon: const Icon(Icons.ios_share_rounded),
            label: const Text("Condividi il tuo anno"),
          ),
        ],
      ],
    );
  }
}

class _Figure extends StatelessWidget {
  final String value;
  final String label;

  const _Figure({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: AppText.display(30).copyWith(fontFeatures: AppText.tabular)),
          Text(label, style: const TextStyle(color: AppColors.textFaint, fontSize: 12)),
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;

  const _Fact({required this.icon, required this.title, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.accent, size: 22),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(color: AppColors.textMuted, fontSize: 13)),
                const SizedBox(height: 2),
                Text(value,
                    style: const TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w700, fontSize: 16)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TopTile extends StatelessWidget {
  final RecapTitle title;

  const _TopTile({required this.title});

  @override
  Widget build(BuildContext context) {
    final movie = Movie(
      id: title.tmdbId,
      mediaType: title.mediaType,
      title: title.title,
      overview: "",
      posterPath: title.posterPath ?? "",
      releaseDate: "",
      voteAverage: 0,
    );
    return Pressable(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => MovieDetailsScreen(movie: movie)),
      ),
      child: SizedBox(
        width: 104,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            PosterImage(posterPath: title.posterPath, title: title.title, width: 104, height: 156),
            const SizedBox(height: 8),
            if (title.rating != null) StarRating(rating: title.rating!, size: 13),
            const SizedBox(height: 2),
            Text(
              title.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppColors.textBody, fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}
