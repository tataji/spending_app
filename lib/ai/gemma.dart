import 'dart:io';
import 'dart:async';
import 'package:crypto/crypto.dart';
import 'package:flutter_edge_ai/flutter_edge_ai.dart';
import 'package:flutter_edge_ai_litertlm/flutter_edge_ai_litertlm.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

abstract interface class IntentModel {
  bool get ready;
  Future<String> generate(String prompt);
}

class GemmaEngine implements IntentModel {
  static const modelUrl='https://huggingface.co/litert-community/Gemma3-1B-IT/resolve/d448835d84411a08f577e25f3afebe528402d73b/Gemma3-1B-IT_multi-prefill-seq_q4_ekv4096.litertlm';
  bool initialized=false, busy=false;
  Future<void> initialize() async {
    await FlutterEdgeAi.initialize(inferenceEngines:const [LiteRtLmEngine()]);
    FlutterEdgeAi.logLevel=EdgeAiLogLevel.none;
    initialized=true;
  }
  @override bool get ready => initialized && FlutterEdgeAi.activeModelSpec != null;
  Future<void> download(String token,void Function(double) progress) async {
    if (!initialized || busy || ready) throw StateError('Model engine unavailable or already installed.');
    busy=true;
    try {
      await FlutterEdgeAi.installModel(modelType:ModelType.gemmaIt,fileType:ModelFileType.litertlm)
        .fromNetwork(modelUrl,token:token,foreground:true)
        .withProgress((v)=>progress(v/100)).install();
    } finally { busy=false; }
  }
  Future<void> importModel(String file,String expectedHash) async {
    if (!initialized || busy || ready) throw StateError('Model engine unavailable or already installed.');
    if (!file.toLowerCase().endsWith('.litertlm')) throw const FormatException('Select the trusted Gemma LiteRT-LM file.');
    if (!RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(expectedHash)) throw const FormatException('A trusted SHA-256 digest is required.');
    busy=true;
    File? copied;
    try {
      final src=File(file);
      final hash=await sha256.bind(src.openRead()).first;
      if(hash.toString()!=expectedHash.toLowerCase()) throw const FormatException('Model checksum mismatch.');
      final dir=await getApplicationSupportDirectory();
      copied=await src.copy(p.join(dir.path,'spendmind_gemma.litertlm'));
      await FlutterEdgeAi.installModel(modelType:ModelType.gemmaIt,fileType:ModelFileType.litertlm)
        .fromFile(copied.path).install();
    } catch (_) {
      if(copied!=null && await copied.exists()) await copied.delete();
      rethrow;
    } finally {busy=false;}
  }
  Future<void> remove() async {
    if (busy || !initialized) throw StateError('Model busy.');
    for (final installed in await FlutterEdgeAi.listInstallations()) {
      await FlutterEdgeAi.uninstallModel(installed.installationId);
    }
    final dir=await getApplicationSupportDirectory();
    final file=File(p.join(dir.path,'spendmind_gemma.litertlm'));
    if(await file.exists()) await file.delete();
  }
  @override Future<String> generate(String prompt) async {
    if (!ready || busy) throw StateError('Model not ready.');
    busy=true;
    try {
      final model=await FlutterEdgeAi.getActiveModel(maxTokens:1024,preferredBackend:PreferredBackend.cpu);
      try {
        final session=await model.openSession(temperature:0.1);
        try {
          await session.addQueryChunk(Message.text(text:prompt,isUser:true));
          try {
            return await session.getResponse().timeout(const Duration(seconds:90));
          } on TimeoutException {
            await session.stopGeneration();
            rethrow;
          }
        } finally { await session.close(); }
      } finally {await model.close();}
    } finally {busy=false;}
  }
}
