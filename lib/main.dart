import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import 'dart:io';

import 'package:receive_sharing_intent/receive_sharing_intent.dart';
// import 'package:android_intent_plus/android_intent.dart';
// import 'package:android_intent_plus/flag.dart';
import 'package:path_provider/path_provider.dart';
import 'package:dynamic_color/dynamic_color.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:file_picker/file_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  static final Color _defaultSeedColor = Colors.blue;

  @override
  Widget build(BuildContext context) {
    return DynamicColorBuilder(
      builder: (ColorScheme? lightDynamic, ColorScheme? darkDynamic) {
        ColorScheme lightColorScheme;
        ColorScheme darkColorScheme;

        if (lightDynamic != null && darkDynamic != null) {
          lightColorScheme = lightDynamic.harmonized();
          darkColorScheme = darkDynamic.harmonized();
        } else {
          lightColorScheme = ColorScheme.fromSeed(seedColor: _defaultSeedColor);
          darkColorScheme = ColorScheme.fromSeed(
            seedColor: _defaultSeedColor,
            brightness: Brightness.dark,
          );
        }

        return MaterialApp(
          title: 'Save To...',
          theme: ThemeData(
            colorScheme: lightColorScheme,
            useMaterial3: true,
          ),
          darkTheme: ThemeData(
            colorScheme: darkColorScheme,
            useMaterial3: true,
          ),
          themeMode: ThemeMode.system,
          home: const HomePage(),
        );
      },
    );
  }
}


class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late StreamSubscription _intentDataStreamSubscription;
  String? _savePath;
  final String _storageKey = 'save_path';

  @override
  void initState() {
    super.initState();
    _loadSavePath();
    _listenForSharedFiles();
  }

  @override
  void dispose() {
    _intentDataStreamSubscription.cancel();
    super.dispose();
  }

  /// Load the saved path from SharedPreferences or set a default.
  Future<void> _loadSavePath() async {
    final prefs = await SharedPreferences.getInstance();
    String? savedPath = prefs.getString(_storageKey);

    if (savedPath == null) {
      if (Platform.isIOS) {
        // The app's own documents directory is a good default.
        final docDir = await getApplicationDocumentsDirectory();
        savedPath = docDir.path;
      }
    }

    setState(() {
      _savePath = savedPath;
    });
  }

  /// Listen for shared files when the app is open or in the background.
  void _listenForSharedFiles() {
    // For sharing any type of files coming from other apps
    _intentDataStreamSubscription =
        ReceiveSharingIntent.instance.getMediaStream().listen(
      (List<SharedMediaFile> value) {
        if (value.isNotEmpty) {
          _handleSharedFiles(value);
        }
      },
      onError: (err) {
        print("getMediaStream error: $err");
      },
    );

    // For sharing any type of files coming from other apps when the app is closed
    ReceiveSharingIntent.instance.getInitialMedia().then((List<SharedMediaFile> value) {
      if (value.isNotEmpty) {
        _handleSharedFiles(value);
      }
    });
  }

  /// Handle the received shared files.
  Future<void> _handleSharedFiles(List<SharedMediaFile> files) async {
    if (_savePath == null) {
      _showSnackBar("Save location not set. Please configure it first.");
      return;
    }

    // Request storage permissions
    PermissionStatus status;
    status = await Permission.manageExternalStorage.request();

    if (status.isGranted) {
      for (var file in files) {
        final fileName = file.path.split('/').last;
        final newPath = '$_savePath/$fileName';
        try {
          await File(file.path).copy(newPath);
          _showSnackBar("Saved: $fileName");
        } catch (e) {
          _showSnackBar("Error saving file: $e");
        }
      }
    }
    else {
      _showSnackBar("Storage permission is required to save files.");
    }
  }

  /// Let the user pick a directory to save files to.
  Future<void> _pickSavePath() async {
    String? selectedDirectory = await FilePicker.platform.getDirectoryPath();

    if (selectedDirectory != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_storageKey, selectedDirectory);
      setState(() {
       _savePath = selectedDirectory;
      });
      _showSnackBar("Save location updated!");
    }
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<bool> _request_per(Permission permission) async{
  AndroidDeviceInfo build =await DeviceInfoPlugin().androidInfo;
  if (build.version.sdkInt >= 30){
      var re=await Permission.manageExternalStorage.request();
      if (re.isGranted) {
        _showSnackBar("Permission granted");
        return true;
      }
      else {
        _showSnackBar("Permission not granted");
        return false;
      }
  }
  else {
    if (await permission.isGranted){
      _showSnackBar("Permission granted");
      return true;
    }
    else {
      var result=await permission.request();
      if (result.isGranted) {
        _showSnackBar("Permission granted");
        return true;
      }
      else {
        _showSnackBar("Permission not granted");
        return false;
      }
    }
  }
}

  // Future<void> _openFolderOnAndroid(String path) async {
  //   print("About to open folder...");
  // }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Save My Files', style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold))),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.start,
            children: <Widget>[

              const Text("""1. Choose a folder

2. Give app storage permission

3. Share any file from anywhere to save a copy in the selected folder

4. Enjoy!
""", textAlign: TextAlign.left, style: TextStyle(color: Colors.grey),),
              const SizedBox(height: 40),
              // OLD LABEL
              //
              // const Text('Current Save Location:', style: TextStyle(fontSize: 16)),

              const Row(
                children: [
                  Text('Current Save Location:', style: TextStyle(fontSize: 16)),
                ],
              ),

              const SizedBox(height: 8),

              // OLD PATH DISPLAY
              //
              // Text(_savePath ?? 'Not set', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18), textAlign: TextAlign.left,),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [

                  // OLD
                  //
                  // Flexible(
                  //   child: Container(
                  //     padding: const EdgeInsets.all(12),
                  //     margin: const EdgeInsets.symmetric(vertical: 12),
                  //     decoration: BoxDecoration(
                  //       color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  //       borderRadius: BorderRadius.circular(12),
                  //       border: Border.all(
                  //         color: Theme.of(context).colorScheme.outline,
                  //       ),
                  //     ),
                  //     child: Text(
                  //       _savePath ?? 'Not set',
                  //       style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  //     ),
                  //   ),
                  // ),

                  Flexible(
                    child: GestureDetector(
                      onLongPress: () {
                        final path = _savePath;
                        if (path != null) {
                          Clipboard.setData(ClipboardData(text: path));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Path copied to clipboard')),
                          );
                        }
                      },
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        margin: const EdgeInsets.symmetric(vertical: 12),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Theme.of(context).colorScheme.outline,
                          ),
                        ),
                        child: Text(
                          _savePath ?? 'Not set',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ),


                  // MAYBE FUTURE IMPLEMENTATION
                  //
                  // const SizedBox(width: 8), 
                  // IconButton.filledTonal(onPressed: () {
                  //   if (_savePath != null) {
                  //     _openFolderOnAndroid(_savePath!);
                  //   } else {
                  //     _showSnackBar("Save location is not set");
                  //   }
                  // }, icon: const Icon(Icons.open_in_new_rounded),)
                ],
              ),


              const SizedBox(height: 24),
              OutlinedButton.icon(
                icon: const Icon(Icons.folder_open),
                label: const Text('Change Save Location'),
                onPressed: _pickSavePath,
             ),
              const Spacer(),
              FilledButton.icon(
                icon: const Icon(Icons.shield_outlined),
                label: const Text('Request Storage Permission'),
                onPressed: () async{
                  if (await _request_per(Permission.storage) == true) {
                    print('Permission granted');
                  }
                  else {
                    print('Permission denied');
                  }
                },
              ),
              const SizedBox(height: 70),
            ],
          ),
        ),
      ),
    );
  }
}
