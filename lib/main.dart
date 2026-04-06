import 'dart:io';
import 'package:flutter/material.dart';
import 'package:multicast_dns/multicast_dns.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'mDNS Scanner',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
      ),
      home: const MyHomePage(title: 'LAN Service Scanner'),
    );
  }
}

class ServiceInfo {
  final String name;
  final String type;
  final String? ip;
  final int? port;

  ServiceInfo({required this.name, required this.type, this.ip, this.port});
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key, required this.title});
  final String title;

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  final List<ServiceInfo> _services = [];
  bool _isScanning = false;

  Future<void> _scan() async {
    setState(() {
      _isScanning = true;
      _services.clear();
    });

    const String name = '_services._dns-sd._udp.local';
    final MDnsClient client = MDnsClient();
    await client.start();

    try {
      await for (final PtrResourceRecord ptr in client.lookup<PtrResourceRecord>(
          ResourceRecordQuery.serverPointer(name))) {
        
        final String serviceType = ptr.domainName;
        debugPrint('Found service type: $serviceType');
        
        await for (final PtrResourceRecord instancePtr in client.lookup<PtrResourceRecord>(
            ResourceRecordQuery.serverPointer(serviceType))) {
          
          final String instanceName = instancePtr.domainName;
          debugPrint('Found instance: $instanceName');
          
          String? ip;
          int? port;
          
          // Get SRV record for port and target host
          await for (final SrvResourceRecord srv in client.lookup<SrvResourceRecord>(
              ResourceRecordQuery.service(instanceName))) {
            port = srv.port;
            
            // Get IP address for the target host
            await for (final IPAddressResourceRecord ipRecord in client.lookup<IPAddressResourceRecord>(
                ResourceRecordQuery.addressIPv4(srv.target))) {
              ip = ipRecord.address.address;
              break; 
            }
            break;
          }

          setState(() {
            _services.add(ServiceInfo(
              name: instanceName,
              type: serviceType,
              ip: ip,
              port: port,
            ));
          });
        }
      }
    } catch (e) {
      debugPrint('Error during scan: $e');
    } finally {
      client.stop();
      setState(() {
        _isScanning = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        title: Text(widget.title),
        actions: [
          if (_isScanning)
            const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.0),
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
        ],
      ),
      body: _services.isEmpty && !_isScanning
          ? const Center(child: Text('Tap the button to scan for services'))
          : ListView.builder(
              itemCount: _services.length,
              itemBuilder: (context, index) {
                final service = _services[index];
                return ListTile(
                  leading: const Icon(Icons.lan),
                  title: Text(service.name),
                  subtitle: Text('${service.type}\nIP: ${service.ip ?? 'Unknown'}, Port: ${service.port ?? 'Unknown'}'),
                  isThreeLine: true,
                );
              },
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: _isScanning ? null : _scan,
        tooltip: 'Scan',
        child: const Icon(Icons.search),
      ),
    );
  }
}
