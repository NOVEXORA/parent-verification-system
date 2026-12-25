import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

class CameraCapturePage extends StatefulWidget {
  const CameraCapturePage({super.key});

  @override
  State<CameraCapturePage> createState() => _CameraCapturePageState();
}

class _CameraCapturePageState extends State<CameraCapturePage> {
  CameraController? _controller;
  List<CameraDescription> _cameras = [];
  int _selectedCameraIndex = 0;
  String? _error;
  bool _isCapturing = false;
  bool _isSwitchingCamera = false;

  @override
  void initState() {
    super.initState();
    _initializeCamera();
  }

  Future<void> _initializeCamera() async {
    CameraController? pendingController;
    try {
      final cameras = _cameras.isEmpty ? await availableCameras() : _cameras;
      if (cameras.isEmpty) {
        throw CameraException(
          'no-cameras',
          'No camera was found on this device.',
        );
      }

      final frontCameraIndex = cameras.indexWhere(
        (camera) => camera.lensDirection == CameraLensDirection.front,
      );
      final cameraIndex = frontCameraIndex < 0 ? 0 : frontCameraIndex;
      final controller = CameraController(
        cameras[cameraIndex],
        ResolutionPreset.high,
        enableAudio: false,
      );
      pendingController = controller;
      await controller.initialize();

      if (!mounted) {
        await controller.dispose();
        pendingController = null;
        return;
      }

      setState(() {
        _cameras = cameras;
        _selectedCameraIndex = cameraIndex;
        _controller = controller;
        _error = null;
      });
      pendingController = null;
    } catch (error) {
      await pendingController?.dispose();
      if (!mounted) return;
      setState(() {
        _error = 'Could not open the camera: $error';
      });
    }
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2 ||
        _controller == null ||
        _isCapturing ||
        _isSwitchingCamera) {
      return;
    }

    final currentDirection = _cameras[_selectedCameraIndex].lensDirection;
    var nextCameraIndex = _cameras.indexWhere(
      (camera) => camera.lensDirection != currentDirection,
    );
    if (nextCameraIndex < 0) {
      nextCameraIndex = (_selectedCameraIndex + 1) % _cameras.length;
    }

    setState(() {
      _isSwitchingCamera = true;
      _error = null;
    });

    final previousController = _controller;
    setState(() => _controller = null);
    await previousController?.dispose();

    CameraController? pendingController;
    try {
      final controller = CameraController(
        _cameras[nextCameraIndex],
        ResolutionPreset.high,
        enableAudio: false,
      );
      pendingController = controller;
      await controller.initialize();

      if (!mounted) {
        await controller.dispose();
        pendingController = null;
        return;
      }

      setState(() {
        _selectedCameraIndex = nextCameraIndex;
        _controller = controller;
        _isSwitchingCamera = false;
      });
      pendingController = null;
    } catch (error) {
      await pendingController?.dispose();
      if (!mounted) return;
      setState(() {
        _error = 'Could not switch camera: $error';
        _isSwitchingCamera = false;
      });
    }
  }

  Future<void> _capturePhoto() async {
    final controller = _controller;
    if (controller == null || _isCapturing) return;

    setState(() {
      _isCapturing = true;
      _error = null;
    });

    try {
      final photo = await controller.takePicture();
      final bytes = await photo.readAsBytes();
      if (mounted) {
        Navigator.of(context).pop<Uint8List>(bytes);
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = 'Could not capture the photo: $error';
          _isCapturing = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Take Photo'),
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        actions: [
          if (_cameras.length > 1)
            IconButton(
              onPressed: _isCapturing || _isSwitchingCamera
                  ? null
                  : _switchCamera,
              tooltip:
                  _cameras[_selectedCameraIndex].lensDirection ==
                          CameraLensDirection.front
                      ? 'Switch to back camera'
                      : 'Switch to front camera',
              icon: const Icon(Icons.cameraswitch),
            ),
        ],
      ),
      body: controller == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_error == null || _isSwitchingCamera)
                      const CircularProgressIndicator(color: Colors.white)
                    else
                      Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white),
                      ),
                    if (_error != null) ...[
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: _initializeCamera,
                        child: const Text('Try again'),
                      ),
                    ],
                  ],
                ),
              ),
            )
          : Column(
              children: [
                Expanded(
                  child: Center(
                    child: CameraPreview(controller),
                  ),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.redAccent),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: FloatingActionButton(
                    onPressed: _isCapturing ? null : _capturePhoto,
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.black,
                    child: _isCapturing
                        ? const CircularProgressIndicator()
                        : const Icon(Icons.camera_alt),
                  ),
                ),
              ],
            ),
    );
  }
}
