package com.cinemapp.repository;

import com.cinemapp.entity.Follow;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface FollowRepository extends JpaRepository<Follow, UUID> {

    Optional<Follow> findByFollowerIdAndFollowedId(UUID followerId, UUID followedId);

    boolean existsByFollowerIdAndFollowedId(UUID followerId, UUID followedId);

    long countByFollowerId(UUID followerId);

    long countByFollowedId(UUID followedId);

    @Query("SELECT f.followed.id FROM Follow f WHERE f.follower.id = :followerId")
    List<UUID> findFollowedIds(@Param("followerId") UUID followerId);
}
