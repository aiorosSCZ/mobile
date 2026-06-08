import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import '../theme.dart';
import '../services/api_service.dart';

class MechanicJobDetailsPage extends StatefulWidget {
  const MechanicJobDetailsPage({super.key});

  @override
  State<MechanicJobDetailsPage> createState() => _MechanicJobDetailsPageState();
}

class _MechanicJobDetailsPageState extends State<MechanicJobDetailsPage> {
  GoogleMapController? _mapController;
  LatLng _clientPosition = const LatLng(-16.5000, -68.1500); // Simulada
  bool _loadingLocation = true;
  String _currentState = "Asignado"; // Asignado, En camino, Atendiendo, Finalizado
  final ApiService _apiService = ApiService();
  bool _argsLoaded = false;

  @override
  void initState() {
    super.initState();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_argsLoaded) {
      final args = ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
      if (args != null) {
        final double? lat = args['lat'];
        final double? lng = args['lng'];
        if (lat != null && lng != null) {
          _clientPosition = LatLng(lat, lng);
        }
        if (args['estado'] != null) {
          _currentState = args['estado'];
        }
      }
      _argsLoaded = true;
      _getUserLocation();
    }
  }

  Future<void> _getUserLocation() async {
    try {
      if (_clientPosition.latitude == -16.5000) {
        Position position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high,
        );
        if (mounted) {
          setState(() {
            _clientPosition = LatLng(position.latitude + 0.01, position.longitude + 0.01);
            _loadingLocation = false;
          });
        }
      } else {
        if (mounted) {
          setState(() {
            _loadingLocation = false;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loadingLocation = false);
      }
    }
  }

  void _updateState(int? idIncidente) async {
    if (_currentState == "Por Pagar") {
      // Validar si el cliente ya pagó
      try {
        if (idIncidente != null) {
          final trackResp = await _apiService.getIncidenteTracking(idIncidente);
          if (trackResp.statusCode == 200) {
            final data = trackResp.data;
            bool pagoHecho = data['pago_completado'] ?? false;
            if (!pagoHecho) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text("⚠️ Pago Pendiente: El cliente aún no ha pagado. Pídele que realice el pago en su app móvil."),
                  backgroundColor: Colors.orangeAccent,
                )
              );
              return; // Bloquear la finalización
            }
          }
        }
      } catch (e) {
        debugPrint("Error validando pago: $e");
      }
    }

    String nuevoEstado = "Asignado";
    if (_currentState == "Asignado") {
      nuevoEstado = "En Camino";
    } else if (_currentState == "En Camino" || _currentState == "En camino") {
      nuevoEstado = "Atendido";
    } else if (_currentState == "Atendido") {
      nuevoEstado = "Por Pagar";
    } else if (_currentState == "Por Pagar") {
      nuevoEstado = "Completado";
    }



    try {
      if (idIncidente != null) {
        if (_currentState == "Asignado") {
          await _apiService.tecnicoAceptaServicio(idIncidente);
        } else {
          await _apiService.actualizarEstadoIncidente(idIncidente, nuevoEstado);
        }
      }
    } catch (e) {
      debugPrint("Error al actualizar estado en el backend: $e");
    }

    setState(() {
      _currentState = nuevoEstado;
    });

    if (_currentState == "Completado") {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Servicio finalizado exitosamente."),
          backgroundColor: AppTheme.secondaryGreen,
        )
      );
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Obtener argumentos si se pasaron
    final Map<String, dynamic>? args = ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
    final cliente = args?['cliente'] ?? "Carlos Mendoza";
    final vehiculo = args?['vehiculo'] ?? "Toyota Corolla (Blanco)";
    final problema = args?['problema'] ?? "Batería muerta / No arranca";
    final idIncidente = args?['id'] ?? "INC-104";
    final int? idIncInt = args?['id_incidente'];
    final int? idAsistencia = args?['id_asistencia'];

    return Scaffold(
      body: Stack(
        children: [
          // Mapa
          Positioned.fill(
            child: GoogleMap(
              initialCameraPosition: CameraPosition(
                target: _clientPosition,
                zoom: 14.0,
              ),
              myLocationEnabled: true,
              zoomControlsEnabled: false,
              markers: {
                Marker(
                  markerId: const MarkerId('cliente_pos'),
                  position: _clientPosition,
                  infoWindow: InfoWindow(title: "Cliente: $cliente"),
                  icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
                )
              },
              onMapCreated: (controller) {
                _mapController = controller;
              },
            ),
          ),

          if (_loadingLocation)
            const Center(child: CircularProgressIndicator(color: AppTheme.primaryBlue)),

          // Back Button
          Positioned(
            top: 50,
            left: 20,
            child: Container(
              decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
              child: IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppTheme.textDark),
                onPressed: () => Navigator.pop(context),
              ),
            ),
          ),

          // Tarjeta inferior de gestión
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: const BoxDecoration(
                color: AppTheme.bgLight,
                borderRadius: BorderRadius.only(topLeft: Radius.circular(32), topRight: Radius.circular(32)),
                boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 20, offset: Offset(0, -5))],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        idIncidente,
                        style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 18, color: AppTheme.primaryBlue),
                      ),
                      _buildStatusBadge(),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(cliente, style: GoogleFonts.outfit(fontSize: 22, fontWeight: FontWeight.bold)),
                  Text(vehiculo, style: GoogleFonts.inter(fontSize: 14, color: AppTheme.textGray)),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                    child: Row(
                      children: [
                        const Icon(Icons.warning_amber_rounded, color: AppTheme.emergencyRed),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(problema, style: GoogleFonts.inter(fontSize: 14, color: AppTheme.textDark)),
                        )
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  
                  _buildActionButton(idIncInt, idAsistencia),
                ],
              ),
            ),
          )
        ],
      ),
    );
  }

  Widget _buildStatusBadge() {
    Color bgColor;
    Color textColor;
    if (_currentState == "Asignado") {
      bgColor = AppTheme.primaryBlue.withOpacity(0.1);
      textColor = AppTheme.primaryBlue;
    } else if (_currentState == "En camino" || _currentState == "En Camino") {
      bgColor = AppTheme.accentYellow.withOpacity(0.1);
      textColor = AppTheme.accentYellow;
    } else if (_currentState == "Atendido" || _currentState == "Atendiendo") {
      bgColor = Colors.teal.withOpacity(0.1);
      textColor = Colors.teal;
    } else if (_currentState == "Requiere Traslado") {
      bgColor = Colors.orange.withOpacity(0.1);
      textColor = Colors.orange.shade800;
    } else if (_currentState == "En Remolque" || _currentState == "En Remolque al Taller") {
      bgColor = Colors.deepPurple.withOpacity(0.1);
      textColor = Colors.deepPurple;
    } else if (_currentState == "Ingresado a Taller") {
      bgColor = Colors.blueGrey.withOpacity(0.1);
      textColor = Colors.blueGrey;
    } else {
      bgColor = AppTheme.secondaryGreen.withOpacity(0.1);
      textColor = AppTheme.secondaryGreen;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(color: bgColor, borderRadius: BorderRadius.circular(12)),
      child: Text(
        _currentState,
        style: GoogleFonts.inter(fontSize: 12, fontWeight: FontWeight.bold, color: textColor),
      ),
    );
  }

  void _mostrarDiagnosticoDialog(int? idAsistencia, int? idIncidente) {
    if (idAsistencia == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("⚠️ Error: No se encontró el ID de la asistencia en este trabajo."),
          backgroundColor: Colors.redAccent,
        )
      );
      return;
    }

    final diagnosticoController = TextEditingController();
    final motivoController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          "Solicitar Remolque / Grúa",
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Por favor, ingresa el diagnóstico técnico para el conductor:",
              style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textGray),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: diagnosticoController,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: "¿Qué problema técnico encontró?",
                labelStyle: GoogleFonts.inter(fontSize: 14),
                hintText: "Ej. Carbonilla en el motor, el vehículo no va a arrancar.",
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: motivoController,
              decoration: InputDecoration(
                labelText: "¿Por qué no se puede reparar aquí?",
                labelStyle: GoogleFonts.inter(fontSize: 14),
                hintText: "Ej. Requiere desarmado y herramientas especiales del taller.",
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text("Cancelar", style: GoogleFonts.outfit(color: AppTheme.textGray)),
          ),
          ElevatedButton(
            onPressed: () async {
              final diag = diagnosticoController.text.trim();
              final mot = motivoController.text.trim();
              if (diag.isEmpty || mot.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("Por favor complete todos los campos requeridos.")),
                );
                return;
              }
              Navigator.pop(ctx);

              setState(() => _loadingLocation = true);
              try {
                await _apiService.registrarVeredictoTraslado(idAsistencia, diag, mot);
                setState(() {
                  _currentState = "Requiere Traslado";
                  _loadingLocation = false;
                });
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text("Veredicto enviado. Esperando decisión del conductor sobre el destino."),
                    backgroundColor: AppTheme.primaryBlue,
                  )
                );
              } catch (e) {
                setState(() => _loadingLocation = false);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text("Error al registrar veredicto: $e"), backgroundColor: Colors.red),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryBlue,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: Text("Enviar al Conductor", style: GoogleFonts.outfit(fontWeight: FontWeight.bold, color: Colors.white)),
          )
        ],
      ),
    );
  }

  Widget _buildActionButton(int? idIncInt, int? idAsistencia) {
    if (_currentState == "Asignado") {
      return ElevatedButton.icon(
        onPressed: () => _updateState(idIncInt),
        icon: const Icon(Icons.directions_car_rounded),
        label: Text("Confirmar / En camino", style: GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.bold)),
        style: ElevatedButton.styleFrom(
          backgroundColor: AppTheme.primaryBlue,
          foregroundColor: Colors.white,
          minimumSize: const Size(double.infinity, 54),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      );
    }

    if (_currentState == "En Camino" || _currentState == "En camino") {
      return ElevatedButton.icon(
        onPressed: () => _updateState(idIncInt),
        icon: const Icon(Icons.build_circle_rounded),
        label: Text("Llegué / Atendiendo", style: GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.bold)),
        style: ElevatedButton.styleFrom(
          backgroundColor: AppTheme.accentYellow,
          foregroundColor: Colors.white,
          minimumSize: const Size(double.infinity, 54),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      );
    }

    if (_currentState == "Atendido" || _currentState == "Atendiendo") {
      return Column(
        children: [
          ElevatedButton.icon(
            onPressed: () => _updateState(idIncInt),
            icon: const Icon(Icons.payment_rounded),
            label: Text("Problema Resuelto / Solicitar Pago", style: GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.bold)),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.teal,
              foregroundColor: Colors.white,
              minimumSize: const Size(double.infinity, 50),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: () => _mostrarDiagnosticoDialog(idAsistencia, idIncInt),
            icon: const Icon(Icons.local_shipping_rounded),
            label: Text("No reparable / Solicitar Remolque", style: GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.bold)),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange.shade800,
              foregroundColor: Colors.white,
              minimumSize: const Size(double.infinity, 50),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
          ),
        ],
      );
    }

    if (_currentState == "Requiere Traslado") {
      return Column(
        children: [
          const Center(child: CircularProgressIndicator(color: AppTheme.primaryBlue)),
          const SizedBox(height: 12),
          Text(
            "Esperando que el cliente seleccione el destino...",
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textGray, fontStyle: FontStyle.italic),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: () async {
              if (idIncInt == null) return;
              try {
                final trackResp = await _apiService.getIncidenteTracking(idIncInt);
                if (trackResp.statusCode == 200) {
                  final state = trackResp.data['estado'] ?? "Requiere Traslado";
                  if (state != "Requiere Traslado") {
                    setState(() => _currentState = state);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text("Nuevo estado detectado: $state"), backgroundColor: AppTheme.secondaryGreen),
                    );
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text("Aún sin respuesta del conductor.")),
                    );
                  }
                }
              } catch (e) {
                debugPrint("Error recargando estado: $e");
              }
            },
            icon: const Icon(Icons.refresh_rounded),
            label: const Text("Actualizar Estado"),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryBlue,
              minimumSize: const Size(double.infinity, 48),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          )
        ],
      );
    }

    if (_currentState == "En Remolque") {
      return ElevatedButton.icon(
        onPressed: () async {
          if (idAsistencia == null) return;
          setState(() => _loadingLocation = true);
          try {
            await _apiService.finalizarEnCasa(idAsistencia);
            setState(() {
              _currentState = "Por Pagar";
              _loadingLocation = false;
            });
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text("Entrega en destino confirmada exitosamente. Esperando pago del cliente."),
                backgroundColor: AppTheme.secondaryGreen,
              )
            );
          } catch (e) {
            setState(() => _loadingLocation = false);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text("Error al confirmar entrega: $e"), backgroundColor: Colors.red),
            );
          }
        },
        icon: const Icon(Icons.check_circle_rounded),
        label: Text("Confirmar Entrega en Destino", style: GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.bold)),
        style: ElevatedButton.styleFrom(
          backgroundColor: AppTheme.secondaryGreen,
          foregroundColor: Colors.white,
          minimumSize: const Size(double.infinity, 54),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      );
    }

    if (_currentState == "En Remolque al Taller") {
      return Column(
        children: [
          const Center(child: CircularProgressIndicator(color: AppTheme.primaryBlue)),
          const SizedBox(height: 12),
          Text(
            "Vehículo en ruta de remolque al taller.\nEl ingreso físico debe ser confirmado por el taller en su panel web.",
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(fontSize: 13, color: AppTheme.textDark, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: () async {
              if (idIncInt == null) return;
              try {
                final trackResp = await _apiService.getIncidenteTracking(idIncInt);
                if (trackResp.statusCode == 200) {
                  final state = trackResp.data['estado'] ?? "En Remolque al Taller";
                  if (state != "En Remolque al Taller") {
                    setState(() => _currentState = state);
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text("El taller aún no ha confirmado el ingreso del vehículo.")),
                    );
                  }
                }
              } catch (e) {
                debugPrint("Error recargando estado: $e");
              }
            },
            icon: const Icon(Icons.refresh_rounded),
            label: const Text("Actualizar Estado"),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryBlue,
              minimumSize: const Size(double.infinity, 48),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          )
        ],
      );
    }

    if (_currentState == "Ingresado a Taller") {
      return Column(
        children: [
          Text(
            "¡Vehículo ingresado al taller! 🏭",
            style: GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.bold, color: AppTheme.secondaryGreen),
          ),
          const SizedBox(height: 8),
          Text(
            "Esperando que el cliente realice el pago del servicio de remolque en su aplicación móvil.",
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(fontSize: 12, color: AppTheme.textGray),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: () async {
              if (idIncInt == null) return;
              try {
                final trackResp = await _apiService.getIncidenteTracking(idIncInt);
                if (trackResp.statusCode == 200) {
                  bool pago = trackResp.data['pago_completado'] ?? false;
                  final state = trackResp.data['estado'];
                  if (pago || state == "Completado") {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text("Servicio pagado correctamente. Finalizando."), backgroundColor: AppTheme.secondaryGreen),
                    );
                    Navigator.pop(context);
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text("El cliente aún no ha pagado.")),
                    );
                  }
                }
              } catch (e) {
                debugPrint("Error al verificar: $e");
              }
            },
            icon: const Icon(Icons.payment_rounded),
            label: const Text("Verificar Pago"),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.teal,
              minimumSize: const Size(double.infinity, 48),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          )
        ],
      );
    }

    // Por Pagar
    return ElevatedButton.icon(
      onPressed: () => _updateState(idIncInt),
      icon: const Icon(Icons.check_circle_rounded),
      label: Text("Finalizar Servicio", style: GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.bold)),
      style: ElevatedButton.styleFrom(
        backgroundColor: AppTheme.secondaryGreen,
        foregroundColor: Colors.white,
        minimumSize: const Size(double.infinity, 54),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }
}
