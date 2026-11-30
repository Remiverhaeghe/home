import 'package:image_picker/image_picker.dart';

/// Ouvre l'appareil photo du téléphone et rend le chemin de la photo, ou null si on renonce. L'appli
/// ne demande aucune permission : c'est l'application photo du système qui prend la photo.
Future<String?> capturePhoto() async {
  final vPhoto = await ImagePicker().pickImage(
    source: ImageSource.camera,
    maxWidth: 1600,
    imageQuality: 80,
  );

  return vPhoto?.path;
}
