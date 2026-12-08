package com.cinemapp.service;

import com.cinemapp.dto.user.UserSummaryDto;
import com.cinemapp.entity.Follow;
import com.cinemapp.entity.Notification;
import com.cinemapp.entity.User;
import com.cinemapp.repository.FollowRepository;
import com.cinemapp.repository.UserRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.PageRequest;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class FollowService {

    private final FollowRepository followRepository;
    private final UserRepository userRepository;
    private final NotificationService notificationService;
    private final ModerationService moderationService;

    // Seguire due volte la stessa persona non crea doppioni
    @Transactional
    public void follow(UUID followerId, UUID followedId) {
        if (followerId.equals(followedId)) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Non puoi seguire te stesso");
        }
        if (followRepository.existsByFollowerIdAndFollowedId(followerId, followedId)) return;
        moderationService.requireNotBlocked(followerId, followedId);

        User follower = findUser(followerId);
        User followed = findUser(followedId);
        followRepository.save(Follow.builder().follower(follower).followed(followed).build());
        notificationService.notify(followed, follower, Notification.Type.FOLLOW, null);
    }

    @Transactional
    public void unfollow(UUID followerId, UUID followedId) {
        followRepository.findByFollowerIdAndFollowedId(followerId, followedId).ifPresent(f -> {
            followRepository.delete(f);
            notificationService.removeFollow(followerId, followedId);
        });
    }

    @Transactional(readOnly = true)
    public boolean isFollowing(UUID followerId, UUID followedId) {
        return followerId != null && followRepository.existsByFollowerIdAndFollowedId(followerId, followedId);
    }

    @Transactional(readOnly = true)
    public Set<UUID> followedIds(UUID followerId) {
        return followerId == null ? Set.of() : new HashSet<>(followRepository.findFollowedIds(followerId));
    }

    @Transactional(readOnly = true)
    public long followers(UUID userId) {
        return followRepository.countByFollowedId(userId);
    }

    @Transactional(readOnly = true)
    public long following(UUID userId) {
        return followRepository.countByFollowerId(userId);
    }

    // Ricerca persone per username (me escluso)
    @Transactional(readOnly = true)
    public List<UserSummaryDto> search(String query, UUID me) {
        String q = query == null ? "" : query.trim();
        if (q.length() < 2) return List.of();

        Set<UUID> followed = followedIds(me);
        Set<UUID> hidden = moderationService.hiddenFor(me);
        return userRepository.searchByUsername(q, PageRequest.of(0, 20)).stream()
                .filter(u -> !u.getId().equals(me) && !hidden.contains(u.getId()))
                .map(u -> new UserSummaryDto(u.getId(), u.getUsername(), followed.contains(u.getId()), u.getAvatarVersion()))
                .toList();
    }

    private User findUser(UUID id) {
        return userRepository.findById(id)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Utente non trovato"));
    }
}
