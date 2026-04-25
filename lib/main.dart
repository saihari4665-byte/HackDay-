import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'dart:io';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'chess_ai_controller.dart';

void main() {
  runApp(const CheckmateApp());
}

class CheckmateApp extends StatelessWidget {
  const CheckmateApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Checkmate.ai',
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        scaffoldBackgroundColor: const Color(0xFFF4F6F5),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF155D27),
        ),
      ),
      home: const MainScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  final TextEditingController _usernameController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  bool _isLoading = false;
  String _analysisResult = "Coach is waiting for a game...";
  List<dynamic> _recentGames = [];

  // !!! --- PASTE YOUR NEW API KEY HERE --- !!!
  final _aiController = ChessAIController(apiKey: 'API');

  Future<void> _fetchGamesList() async {
    final username = _usernameController.text.trim();
    if (username.isEmpty) return;

    setState(() {
      _isLoading = true;
      _analysisResult = "Fetching games from Chess.com...";
      _recentGames = [];
    });

    try {
      final now = DateTime.now();
      final year = now.year.toString();
      final month = now.month.toString().padLeft(2, '0');
      final url = Uri.parse('https://api.chess.com/pub/player/$username/games/$year/$month');
      final response = await http.get(url);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          _recentGames = (data['games'] as List).reversed.take(10).toList();
          _analysisResult = "Select a game from the list to analyze.";
          _isLoading = false;
        });
      } else {
        setState(() {
          _analysisResult = "Error: Could not find user.";
          _isLoading = false;
        });
      }
    } catch (e) {
      setState(() {
        _analysisResult = "Network error occurred.";
        _isLoading = false;
      });
    }
  }

  Future<void> _analyzeSpecificGame(String pgn) async {
    setState(() {
      _isLoading = true;
      _analysisResult = "Analyzing tactics with Gemini...";
    });

    String analysis = await _aiController.analyzeGame(pgn);

    setState(() {
      _analysisResult = analysis;
      _isLoading = false;
    });
  }

  Future<void> _analyzeFromCamera() async {
    final XFile? image = await _picker.pickImage(source: ImageSource.camera);
    if (image == null) return;

    setState(() {
      _isLoading = true;
      _analysisResult = "Reading handwriting...";
    });

    // Phase 1: Extract the moves from the image
    String pgn = await _aiController.extractPGN(File(image.path));

    if (pgn.startsWith("Error")) {
      setState(() {
        _analysisResult = pgn;
        _isLoading = false;
      });
      return;
    }

    // --- HACKATHON FIX ---
    // Instead of sending it to the Coach for a long critique,
    // we format the PGN string to add a line break before every move number!
    String formattedMoves = pgn.replaceAllMapped(
        RegExp(r'\s(\d+\.)'),
            (Match m) => '\n\n${m[1]}'
    );
    setState(() {
      // Display the clean, formatted list of moves
      _analysisResult = "### Scanned Score-Sheet\n\n$formattedMoves";
      _isLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    const royalGreen = Color(0xFF155D27);
    const lightGreenBorder = Color(0xFFE8F5E9);

    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // --- TOP: Search Bar ---
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: royalGreen.withOpacity(0.5), width: 1.5),
                  boxShadow: const [
                    BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 2))
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _usernameController,
                        style: const TextStyle(color: Colors.black87, fontWeight: FontWeight.w600),
                        decoration: const InputDecoration(
                          hintText: 'Chess.com ID integration',
                          hintStyle: TextStyle(color: Colors.black38),
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(horizontal: 20, vertical: 15),
                        ),
                        onSubmitted: (_) => _fetchGamesList(),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.search, color: royalGreen),
                      onPressed: _isLoading ? null : _fetchGamesList,
                    ),
                    const SizedBox(width: 8),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // --- MIDDLE TOP: Analyse Games List ---
              const Text("Analyse Games:", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: royalGreen)),
              const SizedBox(height: 8),
              Expanded(
                flex: 2, // Takes up 40% of the middle space
                child: _recentGames.isEmpty
                    ? Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: royalGreen.withOpacity(0.2)),
                  ),
                  child: const Center(child: Text("No games loaded yet.", style: TextStyle(color: Colors.black38))),
                )
                    : ListView.builder(
                  itemCount: _recentGames.length,
                  itemBuilder: (context, index) {
                    final game = _recentGames[index];
                    final white = game['white']['username'];
                    final black = game['black']['username'];
                    final isUserWhite = white.toString().toLowerCase() == _usernameController.text.toLowerCase();

                    // Formats text to match your sketch "You v.s OPP Name"
                    final matchText = isUserWhite ? "You  v.s  $black" : "$white  v.s  You";

                    return InkWell(
                      onTap: _isLoading ? null : () => _analyzeSpecificGame(game['pgn']),
                      child: Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          border: Border.all(color: royalGreen.withOpacity(0.6), width: 1.5),
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: const [
                            BoxShadow(color: Colors.black12, blurRadius: 2, offset: Offset(0, 1))
                          ],
                        ),
                        child: Text(
                          matchText,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black87),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    );
                  },
                ),
              ),

              const SizedBox(height: 16),

              // --- MIDDLE BOTTOM: Coach Section ---
              const Text("Coach:", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: royalGreen)),
              const SizedBox(height: 8),
              Expanded(
                flex: 3, // Takes up 60% of the middle space
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border.all(color: royalGreen.withOpacity(0.3), width: 1.5),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: const [
                      BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 2))
                    ],
                  ),
                  child: _isLoading
                      ? const Center(child: CircularProgressIndicator(color: royalGreen))
                      : SingleChildScrollView(
                    child: MarkdownBody(
                      data: _analysisResult,
                      styleSheet: MarkdownStyleSheet(
                        p: const TextStyle(fontSize: 15, color: Colors.black87, height: 1.5),
                        strong: const TextStyle(fontWeight: FontWeight.bold, color: royalGreen),
                      ),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // --- BOTTOM: Docked Camera Button ---
              SizedBox(
                width: double.infinity,
                height: 60,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: royalGreen,
                    foregroundColor: Colors.white,
                    elevation: 4,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                  ),
                  onPressed: _isLoading ? null : _analyzeFromCamera,
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Padding(
                        padding: EdgeInsets.only(left: 16.0),
                        child: Text("Camera", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
                      ),
                      CircleAvatar(
                        backgroundColor: Colors.white,
                        child: Icon(Icons.camera_alt, color: royalGreen),
                      )
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}