package com.cinemapp.repository;

import com.cinemapp.entity.MovieLog;
import com.cinemapp.entity.Review;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface ReviewRepository extends JpaRepository<Review, UUID> {
    Optional<Review> findByLog(MovieLog log);

    List<Review> findByLogIn(Collection<MovieLog> logs);
}
