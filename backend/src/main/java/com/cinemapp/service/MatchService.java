package com.cinemapp.service;

import com.cinemapp.dto.match.LikeCount;
import com.cinemapp.dto.match.MatchStatusResponse;
import com.cinemapp.dto.match.RoomRequest;
import com.cinemapp.dto.match.RoomResponse;
import com.cinemapp.dto.match.RoundDto;
import com.cinemapp.dto.media.MediaDto;
import com.cinemapp.dto.tmdb.TmdbNamedDto;
import com.cinemapp.entity.MatchMember;
import com.cinemapp.entity.MatchSession;
import com.cinemapp.entity.MatchSwipe;
import com.cinemapp.entity.User;
import com.cinemapp.repository.MatchSessionRepository;
import com.cinemapp.repository.MatchSwipeRepository;
import com.cinemapp.repository.UserRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.messaging.simp.SimpMessagingTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.springframework.web.server.ResponseStatusException;

import java.security.SecureRandom;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.UUID;

// Le stanze del Match: da 2 a 8 persone votano gli stessi titoli, round dopo round
@Service
@RequiredArgsConstructor
public class MatchService {

    private static final int POPULAR_PAGES = 5;
    private static final int MAX_RUNTIME_LIMIT = 600;
    private static final String DIGITS = "0123456789";
    private static final SecureRandom RANDOM = new SecureRandom();

    private final MatchSessionRepository sessionRepository;
    private final MatchSwipeRepository swipeRepository;
    private final UserRepository userRepository;
    private final MatchRoundService roundService;
    private final TmdbService tmdbService;
    private final SocialService socialService;
    private final SimpMessagingTemplate messagingTemplate;

    @Transactional
    public RoomResponse create(UUID me, RoomRequest request) {
        User host = findUser(me);
        String mood = Moods.isValid(request.getMood()) ? request.getMood() : null;
        Integer maxRuntime = request.getMaxRuntime() == null ? null
                : Math.max(1, Math.min(request.getMaxRuntime(), MAX_RUNTIME_LIMIT));

        MatchSession session = MatchSession.builder()
                .host(host)
                .status(MatchSession.MatchStatus.WAITING)
                .roomCode(generateRoomCode())
                .mediaType("tv".equals(request.getMediaType()) ? "tv" : "movie")
                .source("watchlists".equals(request.getSource()) ? "watchlists" : "popular")
                .genreId(request.getGenreId())
                .providerId(request.getProviderId())
                .mood(mood)
                .maxRuntime(maxRuntime)
                .ourServices(Boolean.TRUE.equals(request.getOurServices()))
                .currentRound(1)
                .build();
        // Senza filtri parto da una delle prime pagine a caso: ogni stanza ha titoli diversi.
        // Con i filtri i risultati sono meno, quindi parto dalla prima
        session.setMoviePage(roundService.filtersFor(session).isFiltered() ? 1 : RANDOM.nextInt(POPULAR_PAGES) + 1);
        session.addMember(host);

        sessionRepository.save(session);
        return toResponse(session);
    }

    // Chi è già nella stanza può rientrare; si può entrare anche a round iniziato
    @Transactional
    public RoomResponse join(UUID me, String roomCode) {
        MatchSession session = lock(roomCode);
        if (!session.isMember(me)) {
            if (session.getMembers().size() >= MatchSession.MAX_MEMBERS) {
                throw new ResponseStatusException(HttpStatus.CONFLICT,
                        "La stanza è al completo: al massimo " + MatchSession.MAX_MEMBERS + " persone");
            }
            session.addMember(findUser(me));
            sessionRepository.save(session);
        }
        return toResponse(session);
    }

    @Transactional(readOnly = true)
    public RoomResponse room(UUID me, String roomCode) {
        MatchSession session = find(roomCode);
        requireMember(session, me);
        return toResponse(session);
    }

    // Chi ha creato la stanza dà il via quando sono entrati tutti
    @Transactional
    public RoomResponse start(UUID me, String roomCode) {
        MatchSession session = lock(roomCode);
        requireHost(session, me);
        if (session.getMembers().size() < 2) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Serve almeno un'altra persona nella stanza");
        }
        if (session.getStatus() == MatchSession.MatchStatus.WAITING) {
            session.setStatus(MatchSession.MatchStatus.ACTIVE);
            sessionRepository.save(session);
        }
        return toResponse(session);
    }

    // I titoli del round attuale: la prima richiesta li genera (con il lock), le altre li rileggono
    @Transactional
    public RoundDto round(UUID me, String roomCode) {
        MatchSession session = lock(roomCode);
        requireMember(session, me);
        if (session.getStatus() == MatchSession.MatchStatus.WAITING) {
            throw new ResponseStatusException(HttpStatus.CONFLICT,
                    "Aspettiamo che " + session.getHost().getUsername() + " dia il via");
        }
        List<MediaDto> items = roundService.getOrCreateRound(session);
        sessionRepository.save(session);
        return new RoundDto(session.roundOrDefault(), session.mediaTypeOrDefault(), items);
    }

    // Nuovo round con titoli diversi. "fromRound" è il round appena finito: se qualcuno
    // ha già chiesto il nuovo round non ne creo un altro, si entra in quello
    @Transactional
    public RoundDto nextRound(UUID me, String roomCode, int fromRound) {
        MatchSession session = lock(roomCode);
        requireMember(session, me);
        if (session.roundOrDefault() == fromRound) {
            session.setCurrentRound(fromRound + 1);
            session.setRoundItems(null);
            session.setClosedRound(null);
            session.setStatus(MatchSession.MatchStatus.ACTIVE);
        }
        List<MediaDto> items = roundService.getOrCreateRound(session);
        sessionRepository.save(session);
        return new RoundDto(session.roundOrDefault(), session.mediaTypeOrDefault(), items);
    }

    // Se lo stesso titolo viene votato di nuovo (es. rientrando) aggiorno il voto
    @Transactional
    public void swipe(UUID me, String roomCode, String tmdbId, boolean liked) {
        MatchSession session = find(roomCode);
        requireMember(session, me);
        int round = session.roundOrDefault();
        MatchSwipe swipe = swipeRepository.findVote(session.getId(), me, tmdbId, round)
                .orElseGet(() -> MatchSwipe.builder()
                        .session(session)
                        .user(findUser(me))
                        .tmdbId(tmdbId)
                        .round(round)
                        .build());
        swipe.setIsLiked(liked);
        swipeRepository.save(swipe);
    }

    @Transactional
    public MatchStatusResponse finish(UUID me, String roomCode) {
        MatchSession session = lock(roomCode);
        MatchMember member = session.member(me).orElseThrow(this::notMember);
        boolean wasComplete = session.isRoundComplete();
        member.setFinishedRound(session.roundOrDefault());
        return saveAndAnnounce(session, wasComplete);
    }

    // Chi ha creato la stanza chiude il round senza aspettare chi non ha finito
    @Transactional
    public MatchStatusResponse close(UUID me, String roomCode) {
        MatchSession session = lock(roomCode);
        requireHost(session, me);
        if (session.finishedMembers().size() < 2) {
            throw new ResponseStatusException(HttpStatus.CONFLICT,
                    "Per vedere i risultati devono aver votato almeno due persone");
        }
        boolean wasComplete = session.isRoundComplete();
        session.setClosedRound(session.roundOrDefault());
        return saveAndAnnounce(session, wasComplete);
    }

    @Transactional(readOnly = true)
    public MatchStatusResponse result(UUID me, String roomCode) {
        MatchSession session = find(roomCode);
        requireMember(session, me);
        return buildStatus(session);
    }

    // "Lo guardiamo": il titolo entra nel diario di tutti quelli che hanno votato
    // e ognuno riceve un avviso per dargli un voto dopo la visione
    @Transactional
    public MatchStatusResponse pick(UUID me, String roomCode, String tmdbId) {
        MatchSession session = lock(roomCode);
        requireMember(session, me);
        if (!session.isRoundComplete()) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Il round non è ancora concluso");
        }
        int round = session.roundOrDefault();
        if (session.getPickedTmdbId() != null && Objects.equals(session.getPickedRound(), round)) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Avete già scelto cosa guardare");
        }
        boolean inRound = session.getRoundItems() != null && roundService.readItems(session.getRoundItems())
                .stream().anyMatch(m -> m.getId().equals(tmdbId));
        if (!inRound) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Il titolo non fa parte di questo round");
        }

        session.setPickedTmdbId(tmdbId);
        session.setPickedRound(round);
        List<User> viewers = session.finishedMembers().stream().map(MatchMember::getUser).toList();
        socialService.recordMatchPick(viewers, findUser(me), tmdbId, session.mediaTypeOrDefault());
        return saveAndAnnounce(session, false);
    }

    private MatchStatusResponse saveAndAnnounce(MatchSession session, boolean wasComplete) {
        sessionRepository.save(session);
        MatchStatusResponse status = buildStatus(session);
        if (status.getComplete()) {
            if (!wasComplete) session.setStatus(MatchSession.MatchStatus.COMPLETED);
            // Avviso in tempo reale chi sta aspettando, dopo il salvataggio
            String destination = "/topic/match/" + session.getRoomCode();
            afterCommit(() -> messagingTemplate.convertAndSend(destination, status));
        }
        return status;
    }

    MatchStatusResponse buildStatus(MatchSession session) {
        int round = session.roundOrDefault();
        boolean complete = session.isRoundComplete();
        List<UUID> participants = session.finishedMembers().stream().map(m -> m.getUser().getId()).toList();

        Map<String, Long> likes = new LinkedHashMap<>();
        if (complete) {
            swipeRepository.countLikes(session.getId(), participants, round).stream()
                    .sorted(Comparator.comparing(LikeCount::likes).reversed())
                    .forEach(c -> likes.put(c.tmdbId(), c.likes()));
        }
        int total = participants.size();
        List<String> all = new ArrayList<>();
        List<String> majority = new ArrayList<>();
        likes.forEach((id, count) -> {
            if (count == total) all.add(id);
            else if (count * 2 > total) majority.add(id);
        });

        return MatchStatusResponse.builder()
                .round(round)
                .complete(complete)
                .finishedCount(total)
                .memberCount(session.getMembers().size())
                .participants(complete ? total : 0)
                .matchedTmdbIds(all)
                .majorityTmdbIds(majority)
                .likeCounts(likes)
                .pickedTmdbId(Objects.equals(session.getPickedRound(), round) ? session.getPickedTmdbId() : null)
                .build();
    }

    private RoomResponse toResponse(MatchSession session) {
        int round = session.roundOrDefault();
        UUID hostId = session.getHost().getId();
        return RoomResponse.builder()
                .roomCode(session.getRoomCode())
                .status(session.getStatus().name())
                .mediaType(session.mediaTypeOrDefault())
                .source("watchlists".equals(session.getSource()) ? "watchlists" : "popular")
                .hostId(hostId)
                .round(round)
                .description(describe(session))
                .members(session.getMembers().stream()
                        .map(m -> new RoomResponse.MemberDto(m.getUser().getId(), m.getUser().getUsername(),
                                m.getUser().getId().equals(hostId), m.hasFinished(round)))
                        .toList())
                .build();
    }

    // Impostazioni in breve per la sala d'attesa: "Film · Leggero · Fino a 2 h · Sui vostri abbonamenti"
    private String describe(MatchSession session) {
        String type = session.mediaTypeOrDefault();
        List<String> parts = new ArrayList<>();
        parts.add("tv".equals(type) ? "Serie TV" : "Film");
        if ("watchlists".equals(session.getSource())) parts.add("Dalle vostre liste");
        if (session.getGenreId() != null) {
            tmdbService.getGenres(type).stream()
                    .filter(g -> g.getId() != null && g.getId().intValue() == session.getGenreId())
                    .map(TmdbNamedDto::getName).findFirst().ifPresent(parts::add);
        } else if (session.getMood() != null) {
            parts.add(Moods.label(session.getMood()));
        }
        if (session.getMaxRuntime() != null) parts.add("Fino a " + formatMinutes(session.getMaxRuntime()));
        if (session.getProviderId() != null) {
            tmdbService.getProviders(type).stream()
                    .filter(p -> p.getProviderId() != null && p.getProviderId().intValue() == session.getProviderId())
                    .map(TmdbNamedDto::getProviderName).findFirst().ifPresent(parts::add);
        } else if (Boolean.TRUE.equals(session.getOurServices())) {
            parts.add("Sui vostri abbonamenti");
        }
        return String.join(" · ", parts);
    }

    static String formatMinutes(int minutes) {
        if (minutes < 60) return minutes + " min";
        int h = minutes / 60;
        int m = minutes % 60;
        return m == 0 ? h + " h" : h + " h " + m + " min";
    }

    private void afterCommit(Runnable action) {
        if (TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
                @Override
                public void afterCommit() {
                    action.run();
                }
            });
        } else {
            action.run();
        }
    }

    private MatchSession find(String roomCode) {
        return sessionRepository.findByRoomCode(roomCode)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Stanza non trovata"));
    }

    private MatchSession lock(String roomCode) {
        return sessionRepository.findByRoomCodeForUpdate(roomCode)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Stanza non trovata"));
    }

    private void requireMember(MatchSession session, UUID userId) {
        if (!session.isMember(userId)) throw notMember();
    }

    private void requireHost(MatchSession session, UUID userId) {
        if (!session.isHost(userId)) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Solo chi ha creato la stanza può farlo");
        }
    }

    private ResponseStatusException notMember() {
        return new ResponseStatusException(HttpStatus.FORBIDDEN, "Non fai parte di questa stanza");
    }

    private User findUser(UUID userId) {
        return userRepository.findById(userId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Utente non trovato"));
    }

    // Codice a 6 cifre non ancora usato da un'altra stanza
    private String generateRoomCode() {
        for (int attempt = 0; attempt < 20; attempt++) {
            StringBuilder sb = new StringBuilder(6);
            for (int i = 0; i < 6; i++) sb.append(DIGITS.charAt(RANDOM.nextInt(DIGITS.length())));
            String code = sb.toString();
            if (sessionRepository.findByRoomCode(code).isEmpty()) return code;
        }
        throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE, "Riprova tra un attimo");
    }
}
