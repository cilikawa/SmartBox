import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:device_info_plus/device_info_plus.dart';

class ImagePickerService {
  static final ImagePicker _picker = ImagePicker();

  static Future<void> showImageSourceDialog(
    BuildContext context,
    Function(File) onImageSelected,
  ) async {
    await showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('选择图片来源'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.camera_alt),
                title: const Text('拍照'),
                onTap: () async {
                  Navigator.pop(context);
                  await getImage(ImageSource.camera, onImageSelected);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library),
                title: const Text('从相册选择'),
                onTap: () async {
                  Navigator.pop(context);
                  await getImage(ImageSource.gallery, onImageSelected);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  static Future<bool> _checkPermission(ImageSource source) async {
    if (source == ImageSource.camera) {
      var status = await Permission.camera.status;
      if (status.isDenied) {
        status = await Permission.camera.request();
      }
      return status.isGranted;
    } else {
      // 检查 Android 版本
      if (Platform.isAndroid) {
        final androidInfo = await DeviceInfoPlugin().androidInfo;
        if (androidInfo.version.sdkInt >= 33) {
          // Android 13 及以上使用 photos 权限
          var status = await Permission.photos.status;
          if (status.isDenied) {
            status = await Permission.photos.request();
          }
          return status.isGranted;
        } else {
          // Android 12 及以下使用 storage 权限
          var status = await Permission.storage.status;
          if (status.isDenied) {
            status = await Permission.storage.request();
          }
          return status.isGranted;
        }
      } else {
        // iOS 使用 photos 权限
        var status = await Permission.photos.status;
        if (status.isDenied) {
          status = await Permission.photos.request();
        }
        return status.isGranted;
      }
    }
  }

  static Future<void> getImage(
    ImageSource source,
    Function(File) onImageSelected,
  ) async {
    // 检查权限
    bool hasPermission = await _checkPermission(source);
    if (!hasPermission) {
      return;
    }

    try {
      final XFile? pickedFile = await _picker.pickImage(source: source);
      if (pickedFile == null) return;

      // 压缩图片
      File compressedImage = await _compressImage(File(pickedFile.path));
      onImageSelected(compressedImage);
    } catch (e) {
      print('Error picking image: $e');
    }
  }

  static Future<File> _compressImage(File file) async {
    // 读取图片文件
    List<int> bytes = await file.readAsBytes();
    Uint8List imageBytes = Uint8List.fromList(bytes);
    img.Image? image = img.decodeImage(imageBytes);

    if (image == null) return file;

    // 计算新的尺寸，保持宽高比
    int maxWidth = 800;
    int maxHeight = 800;
    double ratio = image.width / image.height;

    int newWidth = image.width;
    int newHeight = image.height;

    if (newWidth > maxWidth) {
      newWidth = maxWidth;
      newHeight = (newWidth / ratio).round();
    }

    if (newHeight > maxHeight) {
      newHeight = maxHeight;
      newWidth = (newHeight * ratio).round();
    }

    // 调整图片大小
    img.Image resizedImage = img.copyResize(
      image,
      width: newWidth,
      height: newHeight,
    );

    // 获取临时目录
    final tempDir = await getTemporaryDirectory();
    final tempPath = tempDir.path;
    final targetPath = '$tempPath/${DateTime.now().millisecondsSinceEpoch}.jpg';

    // 保存压缩后的图片
    File compressedFile = File(targetPath);
    await compressedFile.writeAsBytes(img.encodeJpg(resizedImage, quality: 85));

    return compressedFile;
  }
} 