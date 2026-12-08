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

    @Query("SELECT f.followed.username FROM Follow f WHERE f.follower.id = :userId")
    List<String> findFollowingNames(@Param("userId") UUID userId);

    @Query("SELECT f.follower.username FROM Follow f WHERE f.followed.id = :userId")
    List<String> findFollowerNames(@Param("userId") UUID userId);
}
