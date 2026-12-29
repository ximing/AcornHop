import { View, Text, StyleSheet, Modal, TouchableOpacity } from 'react-native';
import { Ionicons } from '@expo/vector-icons';
import { CameraView, useCameraPermissions } from 'expo-camera';
import { useService, observer } from '@rabjs/react';
import { ThemeService } from '../../services/theme.service';
import type { AuthTokens } from '@zen-send/shared';

interface QrScannerProps {
  visible: boolean;
  onClose: () => void;
  onScan: (result: { tokens: AuthTokens; serverUrl: string }) => void;
}

function QrScannerInner({ visible, onClose, onScan }: QrScannerProps) {
  const themeService = useService(ThemeService);
  const colors = themeService.colors;
  const [permission, requestPermission] = useCameraPermissions();

  const handleBarCodeScanned = (data: string) => {
    // Parse QR code: https://acornhop.aimo.plus/api/auth/qr-login?data={tokens}
    try {
      const url = new URL(data);
      const dataParam = url.searchParams.get('data');
      // Extract server base URL (e.g., https://acornhop.aimo.plus)
      const serverUrl = `${url.protocol}//${url.host}`;
      if (dataParam) {
        const tokens: AuthTokens = JSON.parse(decodeURIComponent(dataParam));
        if (tokens.accessToken && tokens.refreshToken && tokens.user) {
          onScan({ tokens, serverUrl });
        }
      }
    } catch {
      // Invalid URL format
    }
  };

  if (!permission) {
    return null;
  }

  if (!permission.granted) {
    return (
      <Modal visible={visible} onRequestClose={onClose}>
        <View style={[styles.container, { backgroundColor: colors.bgAuth }]}>
          <Text style={[styles.message, { color: colors.textPrimary }]}>扫码登录需要使用相机</Text>
          <TouchableOpacity
            style={[styles.button, { backgroundColor: colors.authPrimary }]}
            onPress={requestPermission}
          >
            <Text style={[styles.buttonText, { color: colors.onAuthPrimary }]}>允许访问相机</Text>
          </TouchableOpacity>
        </View>
      </Modal>
    );
  }

  return (
    <Modal visible={visible} onRequestClose={onClose}>
      <View style={styles.container}>
        <CameraView
          style={styles.camera}
          barcodeScannerSettings={{
            barcodeTypes: ['qr'],
          }}
          onBarcodeScanned={({ data }) => handleBarCodeScanned(data)}
        />
        <View style={styles.overlay}>
          <TouchableOpacity
            style={styles.closeButton}
            onPress={onClose}
            accessibilityLabel="关闭扫码"
          >
            <Ionicons name="close" size={24} color="white" />
          </TouchableOpacity>
          <View style={[styles.frame, { borderColor: colors.authPrimary }]} />
        </View>
      </View>
    </Modal>
  );
}

const styles = StyleSheet.create({
  container: {
    flex: 1,
    justifyContent: 'center',
    alignItems: 'center',
  },
  message: {
    fontSize: 16,
    textAlign: 'center',
    marginBottom: 20,
  },
  button: {
    paddingHorizontal: 24,
    paddingVertical: 12,
    borderRadius: 8,
  },
  buttonText: {
    fontWeight: '600',
  },
  camera: {
    flex: 1,
    width: '100%',
  },
  overlay: {
    ...StyleSheet.absoluteFillObject,
    justifyContent: 'center',
    alignItems: 'center',
  },
  closeButton: {
    position: 'absolute',
    top: 60,
    right: 20,
    width: 40,
    height: 40,
    borderRadius: 20,
    backgroundColor: 'rgba(0,0,0,0.5)',
    justifyContent: 'center',
    alignItems: 'center',
  },
  closeText: {
    color: 'white',
    fontSize: 20,
  },
  frame: {
    width: 250,
    height: 250,
    borderWidth: 2,
    borderRadius: 16,
  },
});

export default observer(QrScannerInner);
