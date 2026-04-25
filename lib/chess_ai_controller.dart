import 'dart:io';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:google_generative_ai/google_generative_ai.dart';

class ChessAIController {
  final String apiKey;
  late final GenerativeModel visionModel;
  late final GenerativeModel textModel;

  ChessAIController({required this.apiKey}) {
    // Using Flash for both to stay safely inside the free tier!
    visionModel = GenerativeModel(model: 'gemini-2.5-flash', apiKey: apiKey);
    textModel = GenerativeModel(model: 'gemini-2.5-flash', apiKey: apiKey);
  }

  /// Phase 1: Extracts PGN from a physical score-sheet image
  Future<String> extractPGN(File imageFile) async {
    try {
      final imageBytes = await imageFile.readAsBytes();
      final prompt = TextPart(
          "You are an expert chess arbiter. Look at this handwritten score-sheet. "
              "Extract all the moves and format them strictly in valid PGN (Portable Game Notation). "
              "Do not include any conversational text, ONLY output the PGN."
      );
      final imagePart = DataPart('image/jpeg', imageBytes);

      final response = await visionModel.generateContent([
        Content.multi([prompt, imagePart])
      ]);

      return response.text ?? "Error: Could not extract moves.";
    } catch (e) {
      return "Error during OCR: $e";
    }
  }

  /// Phase 2: Analyzes the PGN and provides Grandmaster-level coaching
  Future<String> analyzeGame(String pgnData) async {
    try {
      final prompt = [
        Content.text(
            "You are an elite chess grandmaster acting as a harsh but fair coach. "
                "Analyze the following chess game in PGN format:\n\n$pgnData\n\n"
                "Provide the following:\n"
                "1. A brief 1-sentence summary of the game's theme.\n"
                "2. The turning point of the game (specify the move number).\n"
                "3. The biggest blunder or missed opportunity.\n"
                "4. One clear, actionable piece of advice for the player who lost.\n"
                "Format your response in clean Markdown."
        )
      ];

      final response = await textModel.generateContent(prompt);
      return response.text ?? "Error: Could not generate analysis.";
    } catch (e) {
      return "Error during analysis: $e";
    }
  }

  /// Chess.com Integration: Fetches the latest game PGN
  Future<String> fetchLatestChessComGame(String username) async {
    try {
      final now = DateTime.now();
      final year = now.year.toString();
      final month = now.month.toString().padLeft(2, '0');

      final url = Uri.parse('https://api.chess.com/pub/player/$username/games/$year/$month');
      final response = await http.get(url);

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final games = data['games'] as List;

        if (games.isNotEmpty) {
          return games.last['pgn'];
        } else {
          return "Error: No games found for this user this month.";
        }
      } else {
        return "Error: Could not fetch user data. Check username.";
      }
    } catch (e) {
      return "Network error: $e";
    }
  }
}