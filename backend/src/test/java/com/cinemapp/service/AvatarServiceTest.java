package com.cinemapp.service;

import com.cinemapp.entity.User;
import com.cinemapp.entity.UserAvatar;
import com.cinemapp.repository.UserAvatarRepository;
import com.cinemapp.repository.UserRepository;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.web.server.ResponseStatusException;

import javax.imageio.ImageIO;
import java.awt.image.BufferedImage;
import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.util.Optional;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

class AvatarServiceTest {

    private final UserAvatarRepository avatars = mock(UserAvatarRepository.class);
    private final UserRepository users = mock(UserRepository.class);
    private final AvatarService service = new AvatarService(avatars, users);
    private final User anna = User.builder().id(UUID.randomUUID()).username("anna").build();

    private static byte[] png(int width, int height) throws Exception {
        BufferedImage image = new BufferedImage(width, height, BufferedImage.TYPE_INT_ARGB);
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        ImageIO.write(image, "png", out);
        return out.toByteArray();
    }

    @Test
    void laFotoDiventaUnQuadratoJpegRidottoELaVersioneCambia() throws Exception {
        when(users.findById(anna.getId())).thenReturn(Optional.of(anna));

        long version = service.upload(anna.getId(), png(1200, 800));

        ArgumentCaptor<UserAvatar> saved = ArgumentCaptor.forClass(UserAvatar.class);
        verify(avatars).save(saved.capture());
        BufferedImage stored = ImageIO.read(new ByteArrayInputStream(saved.getValue().getImage()));
        assertThat(stored.getWidth()).isEqualTo(AvatarService.SIZE);
        assertThat(stored.getHeight()).isEqualTo(AvatarService.SIZE);
        // JPEG: inizia con FF D8
        assertThat(saved.getValue().getImage()[0]).isEqualTo((byte) 0xFF);
        assertThat(saved.getValue().getImage()[1]).isEqualTo((byte) 0xD8);
        assertThat(anna.getAvatarVersion()).isEqualTo(version);
    }

    @Test
    void unFileCheNonEUnImmagineVieneRifiutato() {
        assertThatThrownBy(() -> service.upload(anna.getId(), "non sono una foto".getBytes()))
                .isInstanceOf(ResponseStatusException.class);
    }

    @Test
    void togliereLaFotoAzzeraLaVersione() {
        anna.setAvatarVersion(123L);
        when(users.findById(anna.getId())).thenReturn(Optional.of(anna));

        service.remove(anna.getId());

        verify(avatars).deleteById(anna.getId());
        assertThat(anna.getAvatarVersion()).isNull();
    }
}
