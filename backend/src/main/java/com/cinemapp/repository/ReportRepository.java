package com.cinemapp.repository;

import com.cinemapp.entity.Report;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.UUID;

public interface ReportRepository extends JpaRepository<Report, UUID> {

    boolean existsByReporterIdAndTargetTypeAndTargetId(UUID reporterId, Report.TargetType type, String targetId);

    List<Report> findByStatusOrderByCreatedAtAsc(String status);

    List<Report> findByTargetTypeAndTargetIdAndStatus(Report.TargetType type, String targetId, String status);

    long countByStatus(String status);
}
