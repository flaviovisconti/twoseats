package com.cinemapp.repository;

import com.cinemapp.entity.SeriesProgress;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface SeriesProgressRepository extends JpaRepository<SeriesProgress, UUID> {

    Optional<SeriesProgress> findByUserIdAndTmdbId(UUID userId, String tmdbId);

    List<SeriesProgress> findByUserIdOrderByUpdatedAtDesc(UUID userId);

    @Query("SELECT p FROM SeriesProgress p JOIN FETCH p.user")
    List<SeriesProgress> findAllWithUser();
}
