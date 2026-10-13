package com.cinemapp.service;

import com.cinemapp.entity.User;
import com.cinemapp.entity.UserAvatar;
import com.cinemapp.repository.UserAvatarRepository;
import com.cinemapp.repository.UserRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import javax.imageio.IIOImage;
import javax.imageio.ImageIO;
import javax.imageio.ImageWriteParam;
import javax.imageio.ImageWriter;
import javax.imageio.stream.ImageOutputStream;
import java.awt.Graphics2D;
import java.awt.RenderingHints;
import java.awt.image.BufferedImage;
import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.time.LocalDateTime;
import java.util.Optional;
import java.util.UUID;

// Foto profilo: il server la ritaglia al centro in un quadrato, la riduce e la ricodifica in JPEG.
// Ricodificare toglie i dati nascosti della foto originale (posizione GPS, modello del telefono)
@Service
@RequiredArgsConstructor
public class AvatarService {

    static final int SIZE = 320;
    static final int MAX_BYTES = 8 * 1024 * 1024;

    private final UserAvatarRepository avatarRepository;
    private final UserRepository userRepository;

    @Transactional
    public long upload(UUID userId, byte[] original) {
        if (original == null || original.length == 0) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Nessuna foto ricevuta");
        }
        if (original.length > MAX_BYTES) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "La foto è troppo grande (massimo 8 MB)");
        }
        BufferedImage source;
        try {
            source = ImageIO.read(new ByteArrayInputStream(original));
        } catch (IOException e) {
            source = null;
        }
        if (source == null) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Formato non supportato: usa una foto JPG o PNG");
        }
        byte[] jpeg = toSquareJpeg(source);
        User user = userRepository.findById(userId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Utente non trovato"));
        avatarRepository.save(UserAvatar.builder()
                .userId(userId)
                .image(jpeg)
                .updatedAt(LocalDateTime.now())
                .build());
        long version = System.currentTimeMillis();
        user.setAvatarVersion(version);
        userRepository.save(user);
        return version;
    }

    @Transactional
    public void remove(UUID userId) {
        avatarRepository.deleteById(userId);
        userRepository.findById(userId).ifPresent(user -> {
            user.setAvatarVersion(null);
            userRepository.save(user);
        });
    }

    @Transactional(readOnly = true)
    public Optional<byte[]> image(UUID userId) {
        return avatarRepository.findById(userId).map(UserAvatar::getImage);
    }

    // Ritaglio quadrato al centro, riduzione a SIZE×SIZE con interpolazione bicubica, JPEG qualità 0.86
    static byte[] toSquareJpeg(BufferedImage source) {
        int side = Math.min(source.getWidth(), source.getHeight());
        int x = (source.getWidth() - side) / 2;
        int y = (source.getHeight() - side) / 2;
        int target = Math.min(SIZE, side);
        BufferedImage out = new BufferedImage(target, target, BufferedImage.TYPE_INT_RGB);
        Graphics2D g = out.createGraphics();
        try {
            g.setRenderingHint(RenderingHints.KEY_INTERPOLATION, RenderingHints.VALUE_INTERPOLATION_BICUBIC);
            g.setRenderingHint(RenderingHints.KEY_RENDERING, RenderingHints.VALUE_RENDER_QUALITY);
            // Sfondo scuro dell'app sotto le eventuali trasparenze dei PNG
            g.setColor(new java.awt.Color(0x14, 0x12, 0x10));
            g.fillRect(0, 0, target, target);
            g.drawImage(source, 0, 0, target, target, x, y, x + side, y + side, null);
        } finally {
            g.dispose();
        }
        try (ByteArrayOutputStream bytes = new ByteArrayOutputStream();
             ImageOutputStream stream = ImageIO.createImageOutputStream(bytes)) {
            ImageWriter writer = ImageIO.getImageWritersByFormatName("jpeg").next();
            ImageWriteParam param = writer.getDefaultWriteParam();
            param.setCompressionMode(ImageWriteParam.MODE_EXPLICIT);
            param.setCompressionQuality(0.86f);
            writer.setOutput(stream);
            writer.write(null, new IIOImage(out, null, null), param);
            writer.dispose();
            stream.flush();
            return bytes.toByteArray();
        } catch (IOException e) {
            throw new ResponseStatusException(HttpStatus.INTERNAL_SERVER_ERROR, "Foto non salvata", e);
        }
    }
}
