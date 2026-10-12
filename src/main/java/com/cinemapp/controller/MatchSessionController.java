package com.cinemapp.controller;

import com.cinemapp.dto.match.JoinRoomRequest;
import com.cinemapp.dto.match.RoomRequest;
import com.cinemapp.dto.match.RoomResponse;
import com.cinemapp.dto.match.MatchOptionsDto;
import com.cinemapp.dto.match.RoundDto;
import com.cinemapp.dto.media.GenreDto;
import com.cinemapp.dto.media.MediaDto;
import com.cinemapp.dto.media.ProviderDto;
import com.cinemapp.service.MatchRoundService;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.RequestParam;
import com.cinemapp.entity.MatchSession;
import com.cinemapp.entity.User;
import com.cinemapp.repository.MatchSessionRepository;
import com.cinemapp.repository.UserRepository;
import com.cinemapp.service.TmdbService;
import com.cinemapp.security.AuthFilter;
import org.springframework.web.bind.annotation.RequestAttribute;
import java.util.UUID;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.server.ResponseStatusException;

import java.security.SecureRandom;
import java.util.List;

@RestController
@RequiredArgsConstructor
public class MatchSessionController {

    private final MatchSessionRepository matchSessionRepository;
    private final UserRepository userRepository;
    private final TmdbService tmdbService;
    private final MatchRoundService matchRoundService;

    private static final int MAX_PROVIDERS = 12;
    private static final int POPULAR_PAGES = 5;
    private static final String DIGITS = "0123456789";
    private static final SecureRandom RANDOM = new SecureRandom();

    @PostMapping("/api/match/create")
    public ResponseEntity<RoomResponse> createRoom(@RequestBody RoomRequest request, @RequestAttribute(AuthFilter.USER_ID) UUID me) {
        User user1 = findUser(me);
        boolean filtered = request.getGenreId() != null || request.getProviderId() != null;

        MatchSession session = MatchSession.builder()
                .user1(user1)
                .user2(null)
                .status(MatchSession.MatchStatus.WAITING)
                .roomCode(generateRoomCode())
                .mediaType("tv".equals(request.getMediaType()) ? "tv" : "movie")
                .source("watchlists".equals(request.getSource()) ? "watchlists" : "popular")
                .genreId(request.getGenreId())
                .providerId(request.getProviderId())
                .currentRound(1)
                // Senza filtri parto da una delle prime pagine a caso: ogni stanza ha titoli diversi.
                // Con i filtri i risultati sono meno, quindi parto dalla prima
                .moviePage(filtered ? 1 : RANDOM.nextInt(POPULAR_PAGES) + 1)
                .build();

        matchSessionRepository.save(session);
        return ResponseEntity.status(HttpStatus.CREATED).body(toResponse(session));
    }

    // Generi e piattaforme tra cui scegliere creando la stanza
    @GetMapping("/api/match/options")
    public ResponseEntity<MatchOptionsDto> getOptions(@RequestParam(defaultValue = "movie") String type) {
        String mediaType = "tv".equals(type) ? "tv" : "movie";
        List<GenreDto> genres = tmdbService.getGenres(mediaType).stream()
                .map(g -> new GenreDto(g.getId(), g.getName()))
                .toList();
        List<ProviderDto> providers = tmdbService.getProviders(mediaType).stream()
                .sorted(java.util.Comparator.comparing(
                        p -> p.getDisplayPriority() == null ? Integer.MAX_VALUE : p.getDisplayPriority()))
                .limit(MAX_PROVIDERS)
                .map(p -> new ProviderDto(p.getProviderId(), p.getProviderName(), p.getLogoPath()))
                .toList();
        return ResponseEntity.ok(new MatchOptionsDto(genres, providers));
    }

    @PostMapping("/api/match/join")
    public ResponseEntity<RoomResponse> joinRoom(@RequestBody JoinRoomRequest request, @RequestAttribute(AuthFilter.USER_ID) UUID me) {
        MatchSession session = matchSessionRepository.findByRoomCode(request.getRoomCode())
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Stanza non trovata"));

        User user = findUser(me);

        boolean isCreator = session.getUser1().getId().equals(user.getId());
        boolean isPartner = session.getUser2() != null && session.getUser2().getId().equals(user.getId());

        // Chi è già nella stanza può rientrare; un terzo utente invece no
        if (!isCreator && !isPartner) {
            if (session.getUser2() != null) {
                throw new ResponseStatusException(HttpStatus.CONFLICT, "La stanza è già al completo");
            }
            session.setUser2(user);
            session.setStatus(MatchSession.MatchStatus.ACTIVE);
            matchSessionRepository.save(session);
        }

        return ResponseEntity.ok(toResponse(session));
    }

    // I titoli del round attuale: stessa lista, nello stesso ordine, per entrambi.
    // La prima richiesta la genera (con il lock sulla stanza), le successive la rileggono
    @GetMapping("/api/match/{roomCode}/movies")
    @Transactional
    public ResponseEntity<RoundDto> getRoundMovies(@PathVariable String roomCode,
                                                   @RequestAttribute(AuthFilter.USER_ID) UUID me) {
        MatchSession session = lockSession(roomCode);
        requireMember(session, me);

        List<MediaDto> items = matchRoundService.getOrCreateRound(session);
        matchSessionRepository.save(session);
        return ResponseEntity.ok(new RoundDto(session.roundOrDefault(), session.mediaTypeOrDefault(), items));
    }

    // Nuovo round con titoli diversi. "fromRound" è il round appena finito: se l'altra
    // persona ha già chiesto il nuovo round, non ne creo un terzo, si entra in quello
    @PostMapping("/api/match/{roomCode}/next-round")
    @Transactional
    public ResponseEntity<RoundDto> nextRound(@PathVariable String roomCode,
                                              @RequestParam int fromRound,
                                              @RequestAttribute(AuthFilter.USER_ID) UUID me) {
        MatchSession session = lockSession(roomCode);
        requireMember(session, me);

        if (session.roundOrDefault() == fromRound) {
            session.setCurrentRound(fromRound + 1);
            session.setRoundItems(null);
            session.setUser1Finished(false);
            session.setUser2Finished(false);
            session.setStatus(MatchSession.MatchStatus.ACTIVE);
        }

        List<MediaDto> items = matchRoundService.getOrCreateRound(session);
        matchSessionRepository.save(session);
        return ResponseEntity.ok(new RoundDto(session.roundOrDefault(), session.mediaTypeOrDefault(), items));
    }

    private MatchSession lockSession(String roomCode) {
        return matchSessionRepository.findByRoomCodeForUpdate(roomCode)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Stanza non trovata"));
    }

    private void requireMember(MatchSession session, UUID userId) {
        boolean member = session.getUser1().getId().equals(userId)
                || (session.getUser2() != null && session.getUser2().getId().equals(userId));
        if (!member) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Non fai parte di questa stanza");
        }
    }

    private RoomResponse toResponse(MatchSession session) {
        return RoomResponse.builder()
                .roomCode(session.getRoomCode())
                .status(session.getStatus().name())
                .mediaType(session.mediaTypeOrDefault())
                .source("watchlists".equals(session.getSource()) ? "watchlists" : "popular")
                .build();
    }

    private User findUser(java.util.UUID userId) {
        if (userId == null) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "userId mancante");
        }
        return userRepository.findById(userId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Utente non trovato"));
    }

    // Codice a 6 cifre non ancora usato da un'altra stanza
    private String generateRoomCode() {
        for (int attempt = 0; attempt < 20; attempt++) {
            String code = randomCode();
            if (matchSessionRepository.findByRoomCode(code).isEmpty()) return code;
        }
        throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE, "Riprova tra un attimo");
    }

    private String randomCode() {
        StringBuilder sb = new StringBuilder(6);
        for (int i = 0; i < 6; i++) {
            sb.append(DIGITS.charAt(RANDOM.nextInt(DIGITS.length())));
        }
        return sb.toString();
    }
}