package com.cinemapp.controller;

import com.cinemapp.dto.match.JoinRoomRequest;
import com.cinemapp.dto.match.RoomRequest;
import com.cinemapp.dto.match.RoomResponse;
import com.cinemapp.dto.tmdb.TmdbMovieDto;
import com.cinemapp.dto.tmdb.TmdbSearchResponseDto;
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

    private static final int ROUND_SIZE = 10;
    private static final int POPULAR_PAGES = 5;
    private static final String DIGITS = "0123456789";
    private static final SecureRandom RANDOM = new SecureRandom();

    @PostMapping("/api/match/create")
    public ResponseEntity<RoomResponse> createRoom(@RequestBody RoomRequest request, @RequestAttribute(AuthFilter.USER_ID) UUID me) {
        User user1 = findUser(me);

        String roomCode = generateRoomCode();

        MatchSession session = MatchSession.builder()
                .user1(user1)
                .user2(null)
                .status(MatchSession.MatchStatus.WAITING)
                .roomCode(roomCode)
                // Una delle prime pagine dei popolari, a caso: ogni stanza ha film diversi
                .moviePage(RANDOM.nextInt(POPULAR_PAGES) + 1)
                .build();

        matchSessionRepository.save(session);

        RoomResponse response = RoomResponse.builder()
                .roomCode(session.getRoomCode())
                .status(session.getStatus().name())
                .build();

        return ResponseEntity.status(HttpStatus.CREATED).body(response);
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

        RoomResponse response = RoomResponse.builder()
                .roomCode(session.getRoomCode())
                .status(session.getStatus().name())
                .build();

        return ResponseEntity.ok(response);
    }

    // I film del round: stessa lista, nello stesso ordine, per entrambi gli utenti
    @GetMapping("/api/match/{roomCode}/movies")
    public ResponseEntity<List<TmdbMovieDto>> getRoundMovies(@PathVariable String roomCode) {
        MatchSession session = matchSessionRepository.findByRoomCode(roomCode)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Stanza non trovata"));

        int page = session.getMoviePage() != null ? session.getMoviePage() : 1;
        TmdbSearchResponseDto popular = tmdbService.getPopularMovies(page);
        if (popular == null || popular.getResults() == null) {
            throw new ResponseStatusException(HttpStatus.BAD_GATEWAY, "TMDB non disponibile");
        }

        List<TmdbMovieDto> movies = popular.getResults().stream()
                .filter(m -> m.getPosterPath() != null)
                .limit(ROUND_SIZE)
                .toList();

        return ResponseEntity.ok(movies);
    }

    private User findUser(java.util.UUID userId) {
        if (userId == null) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "userId mancante");
        }
        return userRepository.findById(userId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Utente non trovato"));
    }

    private String generateRoomCode() {
        StringBuilder sb = new StringBuilder(6);
        for (int i = 0; i < 6; i++) {
            sb.append(DIGITS.charAt(RANDOM.nextInt(DIGITS.length())));
        }
        return sb.toString();
    }
}