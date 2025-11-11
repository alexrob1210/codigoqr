import 'dart:io';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:geolocator/geolocator.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  try {
    final cameras = await availableCameras();
    final firstCamera = cameras.first;
    runApp(MyApp(camera: firstCamera));
  } catch (e) {
    print('Error al inicializar cámara: $e');
    runApp(const MyApp(camera: null));
  }
}

class MyApp extends StatelessWidget {
  final CameraDescription? camera;
  
  const MyApp({super.key, required this.camera});
  
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Recursos Móviles',
      theme: ThemeData(
        primarySwatch: Colors.blue,
      ),
      home: MainScreen(camera: camera),
    );
  }
}

class MainScreen extends StatefulWidget {
  final CameraDescription? camera;
  
  const MainScreen({super.key, required this.camera});
  
  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _currentIndex = 0;
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Recursos Móviles'),
        backgroundColor: Colors.blue,
      ),
      body: _getCurrentScreen(),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) {
          setState(() {
            _currentIndex = index;
          });
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.camera_alt),
            label: 'Cámara',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.location_on),
            label: 'GPS',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.qr_code),
            label: 'QR',
          ),
        ],
      ),
    );
  }
  
  Widget _getCurrentScreen() {
    switch (_currentIndex) {
      case 0:
        return widget.camera != null 
            ? CameraScreen(camera: widget.camera!)
            : const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.no_photography, size: 64, color: Colors.grey), // CORREGIDO: camera_off -> no_photography
                    SizedBox(height: 16),
                    Text(
                      'Cámara no disponible',
                      style: TextStyle(fontSize: 18, color: Colors.grey),
                    ),
                  ],
                ),
              );
      case 1:
        return const GPSScreen();
      case 2:
        return const QRScreen();
      default:
        return const Center(child: Text('Pantalla no encontrada'));
    }
  }
}

class CameraScreen extends StatefulWidget {
  final CameraDescription camera;
  
  const CameraScreen({super.key, required this.camera});
  
  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> {
  late CameraController _controller;
  late Future<void> _initializeControllerFuture;
  XFile? _capturedImage;
  
  @override
  void initState() {
    super.initState();
    _controller = CameraController(
      widget.camera,
      ResolutionPreset.medium,
    );
    _initializeControllerFuture = _controller.initialize();
  }
  
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
  
  Future<void> _takePicture() async {
    try {
      await _initializeControllerFuture;
      
      final image = await _controller.takePicture();
      
      setState(() {
        _capturedImage = image;
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Foto capturada exitosamente'),
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al tomar foto: $e'),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }
  
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Expanded(
            flex: 3,
            child: FutureBuilder<void>(
              future: _initializeControllerFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.done) {
                  return _capturedImage != null
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.file(File(_capturedImage!.path)),
                        )
                      : ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: CameraPreview(_controller),
                        );
                } else {
                  return const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircularProgressIndicator(),
                        SizedBox(height: 16),
                        Text('Inicializando cámara...'),
                      ],
                    ),
                  );
                }
              },
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: _takePicture,
            icon: const Icon(Icons.camera),
            label: const Text('Tomar Foto'),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 15),
            ),
          ),
          if (_capturedImage != null) ...[
            const SizedBox(height: 10),
            ElevatedButton(
              onPressed: () {
                setState(() {
                  _capturedImage = null;
                });
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.grey,
              ),
              child: const Text('Tomar Otra Foto'),
            ),
          ],
        ],
      ),
    );
  }
}

class GPSScreen extends StatefulWidget {
  const GPSScreen({super.key});

  @override
  State<GPSScreen> createState() => _GPSScreenState();
}

class _GPSScreenState extends State<GPSScreen> {
  Position? _currentPosition;
  String _locationMessage = 'Presiona el botón para obtener tu ubicación';
  bool _isLoading = false;
  
  Future<void> _getCurrentLocation() async {
    setState(() {
      _isLoading = true;
      _locationMessage = 'Obteniendo ubicación...';
    });
    
    try {
      // Verificar si el servicio de ubicación está activado
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(() {
          _locationMessage = 'El servicio de ubicación está desactivado';
          _isLoading = false;
        });
        return;
      }
      
      // Solicitar permisos
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          setState(() {
            _locationMessage = 'Permisos de ubicación denegados';
            _isLoading = false;
          });
          return;
        }
      }
      
      if (permission == LocationPermission.deniedForever) {
        setState(() {
          _locationMessage = 'Permisos de ubicación permanentemente denegados. Por favor, habilítalos en configuraciones.';
          _isLoading = false;
        });
        return;
      }
      
      // Obtener ubicación
      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      
      setState(() {
        _currentPosition = position;
        _locationMessage = 'Ubicación obtenida exitosamente';
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _locationMessage = 'Error al obtener ubicación: $e';
        _isLoading = false;
      });
    }
  }
  
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.location_on,
            size: 80,
            color: _currentPosition != null ? Colors.green : Colors.blue,
          ),
          const SizedBox(height: 20),
          Text(
            _locationMessage,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18),
          ),
          const SizedBox(height: 30),
          if (_currentPosition != null) ...[
            Card(
              elevation: 4,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    _buildLocationInfo('Latitud', _currentPosition!.latitude.toStringAsFixed(6)),
                    _buildLocationInfo('Longitud', _currentPosition!.longitude.toStringAsFixed(6)),
                    _buildLocationInfo('Altitud', '${_currentPosition!.altitude.toStringAsFixed(2)} m'),
                    _buildLocationInfo('Precisión', '${_currentPosition!.accuracy?.toStringAsFixed(2) ?? "N/A"} m'),
                    if (_currentPosition!.speed > 0)
                      _buildLocationInfo('Velocidad', '${_currentPosition!.speed.toStringAsFixed(2)} m/s'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
          ],
          const SizedBox(height: 30),
          ElevatedButton.icon(
            onPressed: _isLoading ? null : _getCurrentLocation,
            icon: _isLoading 
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.gps_fixed),
            label: Text(_isLoading ? 'Obteniendo...' : 'Obtener Ubicación'),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 15),
              backgroundColor: _currentPosition != null ? Colors.green : Colors.blue,
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildLocationInfo(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            '$label:',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          Text(
            value,
            style: const TextStyle(fontFamily: 'monospace'),
          ),
        ],
      ),
    );
  }
}

class QRScreen extends StatefulWidget {
  const QRScreen({super.key});

  @override
  State<QRScreen> createState() => _QRScreenState();
}

class _QRScreenState extends State<QRScreen> {
  MobileScannerController cameraController = MobileScannerController();
  String _scannedData = 'Escanea un código QR';
  bool _isScanning = true;
  
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        children: [
          Expanded(
            flex: 3,
            child: Container(
              decoration: BoxDecoration(
                border: Border.all(color: Colors.blue, width: 2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Stack(
                  children: [
                    MobileScanner(
                      controller: cameraController,
                      onDetect: (capture) {
                        final List<Barcode> barcodes = capture.barcodes;
                        for (final barcode in barcodes) {
                          setState(() {
                            _scannedData = barcode.rawValue ?? 'No se pudo leer el código';
                            _isScanning = false;
                          });
                          
                          // Detener el escaneo temporalmente
                          cameraController.stop();
                          
                          // Mostrar resultado
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Código escaneado: $_scannedData'),
                                duration: const Duration(seconds: 3),
                                action: SnackBarAction(
                                  label: 'Continuar',
                                  onPressed: () {
                                    setState(() {
                                      _isScanning = true;
                                    });
                                    cameraController.start();
                                  },
                                ),
                              ),
                            );
                          }
                          break;
                        }
                      },
                    ),
                    CustomPaint(
                      painter: _QROverlayPainter(),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Card(
            elevation: 4,
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  const Text(
                    'Datos Escaneados:',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey[100],
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _scannedData,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 16),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              ElevatedButton.icon(
                onPressed: _isScanning
                    ? null
                    : () {
                        setState(() {
                          _isScanning = true;
                        });
                        cameraController.start();
                      },
                icon: const Icon(Icons.play_arrow),
                label: const Text('Reanudar'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                ),
              ),
              ElevatedButton.icon(
                onPressed: _isScanning
                    ? () {
                        setState(() {
                          _isScanning = false;
                        });
                        cameraController.stop();
                      }
                    : null,
                icon: const Icon(Icons.stop),
                label: const Text('Detener'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                ),
              ),
              ElevatedButton.icon(
                onPressed: () {
                  setState(() {
                    _scannedData = 'Escanea un código QR';
                    _isScanning = true;
                  });
                  cameraController.start();
                },
                icon: const Icon(Icons.refresh),
                label: const Text('Reiniciar'),
              ),
            ],
          ),
        ],
      ),
    );
  }
  
  @override
  void dispose() {
    cameraController.dispose();
    super.dispose();
  }
}

class _QROverlayPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.red
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke;
    
    final centerX = size.width / 2;
    final centerY = size.height / 2;
    const qrSize = 200.0;
    
    final qrRect = Rect.fromCenter(
      center: Offset(centerX, centerY),
      width: qrSize,
      height: qrSize,
    );
    
    canvas.drawRect(qrRect, paint);
    
    const cornerSize = 20.0;
    
    // Esquina superior izquierda
    canvas.drawLine(
      Offset(qrRect.left, qrRect.top + cornerSize),
      Offset(qrRect.left, qrRect.top),
      paint,
    );
    canvas.drawLine(
      Offset(qrRect.left, qrRect.top),
      Offset(qrRect.left + cornerSize, qrRect.top),
      paint,
    );
    
    // Esquina superior derecha
    canvas.drawLine(
      Offset(qrRect.right - cornerSize, qrRect.top),
      Offset(qrRect.right, qrRect.top),
      paint,
    );
    canvas.drawLine(
      Offset(qrRect.right, qrRect.top),
      Offset(qrRect.right, qrRect.top + cornerSize),
      paint,
    );
    
    // Esquina inferior izquierda
    canvas.drawLine(
      Offset(qrRect.left, qrRect.bottom - cornerSize),
      Offset(qrRect.left, qrRect.bottom),
      paint,
    );
    canvas.drawLine(
      Offset(qrRect.left, qrRect.bottom),
      Offset(qrRect.left + cornerSize, qrRect.bottom),
      paint,
    );
    
    // Esquina inferior derecha
    canvas.drawLine(
      Offset(qrRect.right - cornerSize, qrRect.bottom),
      Offset(qrRect.right, qrRect.bottom),
      paint,
    );
    canvas.drawLine(
      Offset(qrRect.right, qrRect.bottom),
      Offset(qrRect.right, qrRect.bottom - cornerSize),
      paint,
    );
  }
  
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return false;
  }
}