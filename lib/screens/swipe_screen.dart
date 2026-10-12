import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:stomp_dart_client/stomp_dart_client.dart';
import '../config/api_config.dart';
import '../models/movie.dart';
import '../providers/auth_provider.dart';
import '../services/api_client.dart';
import '../services/match_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ui/common.dart';
import '../widgets/ui/poster_image.dart';
import '../widgets/ui/poster_tint.dart';
import 'results_screen.dart';

class SwipeScreen extends StatefulWidget {
  final String roomCode;

  // Round già pronto (quando si arriva da "Nuovo round"): evita di richiederlo
  final MatchRound? initialRound;

  const SwipeScreen({super.key, required this.roomCode, this.initialRound});

  @override
  State<SwipeScreen> createState() => _SwipeScreenState();
}

class _SwipeScreenState extends State<SwipeScreen> {
  final MatchService _matchService = MatchService();
  late Future<MatchRound> _roundFuture;
  int _roundNumber = 1;

  // Il round parte solo quando chi ha creato la stanza dà il via
  String? _waitingForPartner;

  // Chi c'è e chi ha già finito di votare, aggiornato mentre si aspetta
  RoomInfo? _room;
  bool _closing = false;

  List<Movie>? _allMovies;
  List<Movie>? _currentMovies;
  bool _isFinished = false;
  bool _resultsShown = false;

  // Swipe ancora in viaggio verso il server: vanno salvati prima di chiudere il round,
  // altrimenti l'ultimo "mi piace" potrebbe non contare nei film in comune
  final List<Future<void>> _pendingSwipes = [];

  // Controllo di riserva mentre si aspetta il partner
  Timer? _resultPolling;

  late StompClient _stompClient;

  // Permette ai pulsanti di far uscire la carta con la stessa animazione dello swipe
  final GlobalKey<_SwipeCardState> _cardKey = GlobalKey<_SwipeCardState>();

  static const int _roundSize = 10;

  @override
  void initState() {
    super.initState();
    _roundFuture = widget.initialRound != null
        ? Future.value(widget.initialRound!)
        : _fetchRound();
    _initStomp();
  }

  // Chiede i titoli del round; se non si è ancora dato il via (409) riprova
  Future<MatchRound> _fetchRound() async {
    while (true) {
      try {
        final round = await _matchService.getRound(widget.roomCode);
        if (mounted) setState(() => _waitingForPartner = null);
        return round;
      } on ApiException catch (e) {
        if (e.statusCode != 409 || !mounted) rethrow;
        setState(() => _waitingForPartner = e.message);
        await Future.delayed(const Duration(seconds: 4));
        if (!mounted) rethrow;
      }
    }
  }

  void _initStomp() {
    _stompClient = StompClient(
      config: StompConfig(
        url: ApiConfig.webSocketUrl,
        // Il server accetta il collegamento solo con il token, e solo per le stanze in cui si è entrati
        stompConnectHeaders: {"Authorization": "Bearer ${ApiClient.token}"},
        onConnect: _onConnect,
        onWebSocketError: (dynamic error) {
          debugPrint("WebSocket error: $error");
        },
        onStompError: (StompFrame frame) {
          debugPrint("Stomp error: ${frame.body}");
        },
      ),
    );
    _stompClient.activate();
  }

  void _onConnect(StompFrame frame) {
    _stompClient.subscribe(
      destination: '/topic/match/${widget.roomCode}',
      callback: (StompFrame frame) {
        if (frame.body != null) {
          _handleMatchResult(frame.body!);
        }
      },
    );
  }

  void _handleMatchResult(String body) {
    final status = MatchStatus.fromJson(jsonDecode(body) as Map<String, dynamic>);
    // Il messaggio può riguardare un round precedente (es. una scelta arrivata in ritardo)
    if (status.complete && status.round == _roundNumber) _showResults(status);
  }

  // Unico punto che apre i risultati: può arrivare dal WebSocket,
  // dalla risposta del "finish" o dal controllo periodico, ma si apre una volta sola
  void _showResults(MatchStatus status) {
    // Arriva anche a chi sta ancora votando, se chi ha creato la stanza chiude il round
    if (!mounted || _resultsShown) return;
    _resultsShown = true;
    _resultPolling?.cancel();

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => ResultsScreen(
          status: status,
          movies: _allMovies ?? [],
          roomCode: widget.roomCode,
        ),
      ),
    );
  }

  String? get _myId => context.read<AuthProvider>().user?["id"]?.toString();

  // Chi ha creato la stanza può vedere i risultati senza aspettare chi non ha finito
  Future<void> _closeRound() async {
    setState(() => _closing = true);
    try {
      final status = await _matchService.closeRound(widget.roomCode);
      if (status.complete) _showResults(status);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyError(e))));
    } finally {
      if (mounted) setState(() => _closing = false);
    }
  }

  void _sendSwipe(Movie movie, bool isLiked) {
    final future = _matchService
        .sendSwipe(widget.roomCode, movie.id.toString(), isLiked)
        .catchError((e) => debugPrint("Errore invio swipe: $e"));
    _pendingSwipes.add(future);
  }

  Future<void> _finishRound() async {
    if (_isFinished) return;
    setState(() {
      _isFinished = true;
    });
    try {
      await Future.wait(_pendingSwipes);
      final status = await _matchService.finishMatch(widget.roomCode);
      if (status.complete) {
        // Gli altri avevano già finito: i risultati sono già qui
        _showResults(status);
        return;
      }
    } catch (e) {
      debugPrint("Errore finish match: $e");
    }
    _startPolling();
  }

  void _startPolling() {
    _resultPolling?.cancel();
    _pollOnce();
    _resultPolling = Timer.periodic(const Duration(seconds: 4), (_) => _pollOnce());
  }

  Future<void> _pollOnce() async {
    try {
      final room = await _matchService.getRoom(widget.roomCode);
      if (mounted) setState(() => _room = room);
      final status = await _matchService.getResult(widget.roomCode);
      if (status.complete) _showResults(status);
    } catch (_) {
      // Riprovo al giro successivo
    }
  }

  void _handlePass(Movie movie) {
    _sendSwipe(movie, false);
    setState(() {
      _currentMovies!.removeAt(0);
    });
    if (_currentMovies!.isEmpty) {
      _finishRound();
    }
  }

  void _handleLike(Movie movie) {
    _sendSwipe(movie, true);
    setState(() {
      _currentMovies!.removeAt(0);
    });
    if (_currentMovies!.isEmpty) {
      _finishRound();
    }
  }

  @override
  void dispose() {
    _resultPolling?.cancel();
    _stompClient.deactivate();
    super.dispose();
  }

  String get _spacedCode {
    final code = widget.roomCode;
    if (code.length != 6) return code;
    return "${code.substring(0, 3)} ${code.substring(3)}";
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          "Stanza $_spacedCode",
          style: AppText.display(20).copyWith(fontFeatures: AppText.tabular),
        ),
      ),
      body: SafeArea(
        child: FutureBuilder<MatchRound>(
          future: _roundFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              if (_waitingForPartner != null) {
                return _buildWaitingPartner();
              }
              return const Center(child: CircularProgressIndicator());
            }

            if (snapshot.hasError) {
              return Center(
                child: MessageState(
                  icon: Icons.cloud_off_rounded,
                  title: "Titoli non disponibili",
                  message: friendlyError(snapshot.error!),
                  isError: true,
                ),
              );
            }

            if (_allMovies == null && snapshot.data != null) {
              _allMovies = snapshot.data!.items;
              _roundNumber = snapshot.data!.round;
            }
            _allMovies ??= [];
            _currentMovies ??= _allMovies!.take(_roundSize).toList();

            if (_currentMovies!.isEmpty) {
              return _buildWaiting();
            }

            final movie = _currentMovies!.first;
            final total = _allMovies!.length.clamp(1, _roundSize);
            final done = total - _currentMovies!.length;

            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: done / total,
                            minHeight: 4,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        "${done + 1} di $total",
                        style: const TextStyle(
                          color: AppColors.textMuted,
                          fontWeight: FontWeight.w600,
                          fontFeatures: AppText.tabular,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: _SwipeCard(
                      key: _cardKey,
                      movie: movie,
                      onDecision: (liked) =>
                          liked ? _handleLike(movie) : _handlePass(movie),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _DecisionButton(
                        icon: Icons.close_rounded,
                        tooltip: "Non stasera",
                        filled: false,
                        onTap: () => _cardKey.currentState?.flyOut(false),
                      ),
                      const SizedBox(width: 32),
                      _DecisionButton(
                        icon: Icons.favorite_rounded,
                        tooltip: "Mi piace",
                        filled: true,
                        onTap: () => _cardKey.currentState?.flyOut(true),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  // Prima del via: si aspetta chi ha creato la stanza
  Widget _buildWaitingPartner() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Si parte tra poco", style: AppText.display(28)),
            const SizedBox(height: 10),
            Text(
              _waitingForPartner ?? "Aspettiamo che chi ha creato la stanza dia il via.",
              style: const TextStyle(color: AppColors.textMuted, fontSize: 16, height: 1.45),
            ),
            const SizedBox(height: 28),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: const LinearProgressIndicator(minHeight: 4),
            ),
          ],
        ),
      ),
    );
  }

  // Fine del proprio round: chi manca ancora, e per chi ha creato la stanza "Vedi i risultati ora"
  Widget _buildWaiting() {
    final members = _room?.members ?? [];
    final done = members.where((m) => m.finished).length;
    final missing = members.where((m) => !m.finished).map((m) => m.username).toList();
    final isHost = _room != null && _room!.hostId == _myId;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Hai finito il tuo round", style: AppText.display(28)),
            const SizedBox(height: 10),
            Text(
              members.isEmpty
                  ? "Aspettiamo le scelte degli altri. I titoli in comune compariranno da soli."
                  : "Hanno finito in $done su ${members.length}. "
                      "${missing.isEmpty ? "" : "Mancano: ${missing.join(", ")}. "}"
                      "I risultati compariranno da soli.",
              style: const TextStyle(color: AppColors.textMuted, fontSize: 16, height: 1.45),
            ),
            const SizedBox(height: 28),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                minHeight: 4,
                value: members.isEmpty ? null : done / members.length,
              ),
            ),
            if (isHost && done >= 2 && missing.isNotEmpty) ...[
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                child: LoadingFilledButton(
                  label: "Vedi i risultati senza aspettare",
                  isLoading: _closing,
                  onPressed: _closeRound,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                "Contano i voti di chi ha già finito.",
                style: TextStyle(color: AppColors.textFaint, fontSize: 13),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// Carta del film da trascinare: a destra "mi piace", a sinistra "non stasera".
// Un colpo veloce basta anche senza arrivare al bordo.
class _SwipeCard extends StatefulWidget {
  final Movie movie;
  final ValueChanged<bool> onDecision;

  const _SwipeCard({super.key, required this.movie, required this.onDecision});

  @override
  State<_SwipeCard> createState() => _SwipeCardState();
}

class _SwipeCardState extends State<_SwipeCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this);
  Animation<Offset>? _animation;
  Offset _drag = Offset.zero;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(() {
      if (_animation != null) setState(() => _drag = _animation!.value);
    });
  }

  @override
  void didUpdateWidget(_SwipeCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Nuovo film: la carta riparte dal centro
    if (oldWidget.movie.id != widget.movie.id) {
      _controller.stop();
      _drag = Offset.zero;
      _leaving = false;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _reduceMotion => MediaQuery.of(context).disableAnimations;

  void _animateTo(Offset target, Duration duration, Curve curve,
      {VoidCallback? then}) {
    _animation = Tween<Offset>(begin: _drag, end: target)
        .animate(CurvedAnimation(parent: _controller, curve: curve));
    _controller.duration = duration;
    _controller.forward(from: 0).whenComplete(() => then?.call());
  }

  // Usato dai pulsanti e dallo swipe completato
  void flyOut(bool liked) {
    if (_leaving) return;
    _leaving = true;
    if (_reduceMotion) {
      widget.onDecision(liked);
      return;
    }
    final width = context.size?.width ?? 400;
    _animateTo(
      Offset((liked ? 1 : -1) * width * 1.4, _drag.dy + 40),
      const Duration(milliseconds: 220),
      AppMotion.easeOut,
      then: () => widget.onDecision(liked),
    );
  }

  void _onPanEnd(DragEndDetails details) {
    if (_leaving) return;
    final width = context.size?.width ?? 400;
    final velocity = details.velocity.pixelsPerSecond.dx;

    if (_drag.dx.abs() > width * 0.3 || velocity.abs() > 900) {
      final liked = (_drag.dx.abs() > 8 ? _drag.dx : velocity) > 0;
      flyOut(liked);
    } else {
      // Non abbastanza: la carta torna al centro con un piccolo rimbalzo
      _animateTo(
        Offset.zero,
        AppMotion.of(context, const Duration(milliseconds: 320)),
        Curves.easeOutBack,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final movie = widget.movie;
    final width = MediaQuery.of(context).size.width;
    final progress = (_drag.dx / (width * 0.3)).clamp(-1.0, 1.0);
    final year =
        movie.releaseDate.length >= 4 ? movie.releaseDate.substring(0, 4) : "";

    return PosterTintBuilder(
      posterPath: movie.posterPath,
      builder: (context, tint) {
        return GestureDetector(
          onPanStart: (_) => _controller.stop(),
          onPanUpdate: (details) {
            if (_leaving) return;
            setState(() => _drag += details.delta);
          },
          onPanEnd: _onPanEnd,
          child: Transform.translate(
            offset: _drag,
            child: Transform.rotate(
              angle: _reduceMotion ? 0 : progress * 0.12,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.card + 8),
                  // La luce della locandina dietro la carta
                  boxShadow: [
                    BoxShadow(
                      color: (tint ?? Colors.black).withOpacity(0.5),
                      offset: const Offset(0, 18),
                      blurRadius: 48,
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.card + 8),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      PosterImage(
                        posterPath: movie.posterPath,
                        title: movie.title,
                        radius: 0,
                        size: "w500",
                      ),
                      // Velo in basso per leggere titolo e trama
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment(0, 0.1),
                            end: Alignment.bottomCenter,
                            colors: [Color(0x00141210), Color(0xF2141210)],
                          ),
                        ),
                      ),
                      Positioned(
                        left: 20,
                        right: 20,
                        bottom: 20,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              movie.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.display(28),
                            ),
                            if (year.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                year,
                                style: const TextStyle(
                                  color: AppColors.textMuted,
                                  fontWeight: FontWeight.w600,
                                  fontFeatures: AppText.tabular,
                                ),
                              ),
                            ],
                            const SizedBox(height: 10),
                            Text(
                              movie.overview,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.textBody,
                                fontSize: 14,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Etichette che compaiono mentre si trascina
                      Positioned(
                        top: 20,
                        left: 20,
                        child: Opacity(
                          opacity: progress > 0 ? progress : 0,
                          child: const _Stamp(
                            label: "Mi piace",
                            color: AppColors.accent,
                            textColor: AppColors.onAccent,
                          ),
                        ),
                      ),
                      Positioned(
                        top: 20,
                        right: 20,
                        child: Opacity(
                          opacity: progress < 0 ? -progress : 0,
                          child: const _Stamp(
                            label: "Non stasera",
                            color: AppColors.textPrimary,
                            textColor: AppColors.background,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Stamp extends StatelessWidget {
  final String label;
  final Color color;
  final Color textColor;

  const _Stamp({
    required this.label,
    required this.color,
    required this.textColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: ShapeDecoration(color: color, shape: const StadiumBorder()),
      child: Text(
        label,
        style: TextStyle(
          color: textColor,
          fontWeight: FontWeight.w800,
          fontSize: 15,
        ),
      ),
    );
  }
}

class _DecisionButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool filled;
  final VoidCallback onTap;

  const _DecisionButton({
    required this.icon,
    required this.tooltip,
    required this.filled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final style = IconButton.styleFrom(
      fixedSize: const Size(68, 68),
      backgroundColor: filled ? AppColors.accent : AppColors.surface,
      foregroundColor: filled ? AppColors.onAccent : AppColors.textPrimary,
      side: filled ? null : const BorderSide(color: AppColors.line, width: 1.5),
    );
    return IconButton(
      tooltip: tooltip,
      onPressed: onTap,
      style: style,
      iconSize: 30,
      icon: Icon(icon),
    );
  }
}
