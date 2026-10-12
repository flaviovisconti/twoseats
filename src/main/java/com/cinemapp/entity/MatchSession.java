package com.cinemapp.entity;

import jakarta.persistence.*;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.util.ArrayList;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

// Una stanza del Match: da 2 a MAX_MEMBERS persone votano gli stessi titoli
@Entity
@Table(name = "match_sessions")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class MatchSession {

    public static final int MAX_MEMBERS = 8;

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    // Chi ha creato la stanza: dà il via e può chiudere un round
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "user1_id", nullable = false)
    private User host;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private MatchStatus status;

    @Column(unique = true, length = 6)
    private String roomCode;

    // Pagina dei titoli popolari da cui parte il primo round: la sceglie il server
    // alla creazione, così tutti vedono gli stessi titoli
    @Column(name = "movie_page")
    private Integer moviePage;

    // Impostazioni scelte da chi crea la stanza
    @Column(name = "media_type")
    private String mediaType;      // "movie" (predefinito) o "tv"

    @Column(name = "round_source")
    private String source;         // "popular" (predefinito) o "watchlists"

    @Column(name = "genre_id")
    private Integer genreId;       // facoltativo

    @Column(name = "provider_id")
    private Integer providerId;    // facoltativo: una piattaforma di streaming

    @Column(name = "mood")
    private String mood;           // facoltativo: "leggero", "tensione", ... (vedi Moods)

    @Column(name = "max_runtime")
    private Integer maxRuntime;    // facoltativo: durata massima in minuti (per le serie, dell'episodio)

    // Solo titoli inclusi negli abbonamenti delle persone nella stanza
    @Column(name = "our_services")
    private Boolean ourServices;

    // Round attuale e i suoi titoli, salvati in JSON: così tutti vedono la stessa lista
    @Column(name = "current_round")
    private Integer currentRound;

    @Column(name = "round_items", columnDefinition = "TEXT")
    private String roundItems;

    // Titoli già proposti nei round precedenti ("movie:123,movie:456"), per non ripeterli
    @Column(name = "used_keys", columnDefinition = "TEXT")
    private String usedKeys;

    // Round chiuso da chi ha creato la stanza senza aspettare chi non ha finito
    @Column(name = "closed_round")
    private Integer closedRound;

    // Titolo scelto alla fine ("Lo guardiamo") e il round in cui è stato scelto
    @Column(name = "picked_tmdb_id")
    private String pickedTmdbId;

    @Column(name = "picked_round")
    private Integer pickedRound;

    @OneToMany(mappedBy = "session", cascade = CascadeType.ALL, orphanRemoval = true)
    @OrderBy("joinedAt ASC")
    @Builder.Default
    private List<MatchMember> members = new ArrayList<>();

    @OneToMany(mappedBy = "session", cascade = CascadeType.ALL, orphanRemoval = true)
    @Builder.Default
    private List<MatchSwipe> swipes = new ArrayList<>();

    public String mediaTypeOrDefault() {
        return "tv".equals(mediaType) ? "tv" : "movie";
    }

    public int roundOrDefault() {
        return currentRound == null ? 1 : currentRound;
    }

    public boolean isHost(UUID userId) {
        return host.getId().equals(userId);
    }

    public Optional<MatchMember> member(UUID userId) {
        return members.stream().filter(m -> m.getUser().getId().equals(userId)).findFirst();
    }

    public boolean isMember(UUID userId) {
        return member(userId).isPresent();
    }

    public List<User> memberUsers() {
        return members.stream().map(MatchMember::getUser).toList();
    }

    public void addMember(User user) {
        members.add(MatchMember.builder().session(this).user(user).build());
    }

    // Chi ha finito di votare il round attuale
    public List<MatchMember> finishedMembers() {
        int round = roundOrDefault();
        return members.stream().filter(m -> m.hasFinished(round)).toList();
    }

    // Il round è concluso quando hanno votato tutti, oppure quando chi ha creato
    // la stanza lo chiude (servono comunque almeno due persone che hanno votato)
    public boolean isRoundComplete() {
        int round = roundOrDefault();
        long finished = finishedMembers().size();
        if (finished < 2) return false;
        return finished == members.size() || (closedRound != null && closedRound == round);
    }

    public enum MatchStatus {
        WAITING,   // si aspetta che entrino gli altri e che chi ha creato la stanza dia il via
        ACTIVE,
        COMPLETED,
        CANCELLED
    }
}
