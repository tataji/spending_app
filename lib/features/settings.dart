import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:file_picker/file_picker.dart';
import 'package:local_auth/local_auth.dart';
import '../ai/gemma.dart';
import '../core/ledger_cubit.dart';
import '../data/gmail_service.dart';
import 'widgets.dart';

class SettingsScreen extends StatefulWidget {
  final GemmaEngine engine;
  final GmailService gmail;
  final bool lockedOnLaunch;
  final ValueChanged<bool> onLockPreference;
  final VoidCallback onLock;
  const SettingsScreen({super.key,required this.engine,required this.gmail,required this.lockedOnLaunch,
    required this.onLockPreference,required this.onLock});
  @override State<SettingsScreen> createState()=>_SettingsState();
}
class _SettingsState extends State<SettingsScreen>{
  bool busy=false;
  double? progress;
  @override Widget build(BuildContext context){
    final cubit=context.watch<LedgerCubit>();
    return ListView(padding:const EdgeInsets.fromLTRB(18,10,18,24),children:[
      const Text('Settings',style:TextStyle(fontSize:25,fontWeight:FontWeight.w800)),
      muted(context,'Control your local data and intelligence'),
      section('On-device intelligence'),
      panel(context,Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[const Icon(Icons.memory_rounded,color:mint,size:30),const SizedBox(width:12),
          Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
            const Text('Gemma 3 1B Instruct',style:TextStyle(fontSize:17,fontWeight:FontWeight.bold)),
            muted(context,widget.engine.ready?'Installed · LiteRT-LM':widget.engine.initialized?'Not installed · rule mode':'Inference runtime initialization failed'),
          ])),
        ]),
        const SizedBox(height:10),const Text('Quantized model downloads separately. One local model handles intent routing; all totals are calculated in Dart.'),
        const SizedBox(height:12),
        if(busy)...[LinearProgressIndicator(value:progress?.clamp(0.0,1.0).toDouble()),const SizedBox(height:10)],
        if(!widget.engine.ready)...[
          SizedBox(width:double.infinity,child:FilledButton.icon(
            onPressed:busy||!widget.engine.initialized?null:download,icon:const Icon(Icons.download),label:const Text('Download Gemma'))),
          SizedBox(width:double.infinity,child:OutlinedButton.icon(onPressed:busy||!widget.engine.initialized?null:importModel,icon:const Icon(Icons.folder_open),label:const Text('Import verified model file'))),
        ]else ...[
          OutlinedButton.icon(onPressed:busy?null:test,icon:const Icon(Icons.play_arrow),label:const Text('Test inference')),
          TextButton.icon(onPressed:busy?null:removeModel,icon:const Icon(Icons.delete_outline),label:const Text('Remove installed model')),
        ],
        muted(context,'Android ARM64, Android 11+ and iOS 15+ native runtime. Actual memory and speed vary by device.'),
      ])),
      section('Privacy'),
      panel(context,Column(children:[
        SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('Device authentication at launch'),
          subtitle:const Text('Use biometrics or device passcode'),value:widget.lockedOnLaunch,onChanged:busy?null:changeLock),
        if(widget.lockedOnLaunch)ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.lock_outline),title:const Text('Lock now'),onTap:busy?null:widget.onLock),
        const Divider(),const ListTile(contentPadding:EdgeInsets.zero,leading:Icon(Icons.enhanced_encryption_outlined),title:Text('Encrypted ledger'),subtitle:Text('SQLCipher · key in secure device storage')),
        ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.link_off),title:const Text('Disconnect Gmail'),
          subtitle:const Text('Revokes connection; imported records remain'),onTap:busy?null:disconnect),
      ])),
      section('Data'),
      panel(context,Column(children:[
        SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('Demo mode'),subtitle:const Text('Show synthetic data only'),value:cubit.state.demo,onChanged:busy?null:(v)async{
          await cubit.toggleDemo(v);
        }),
        const Divider(),ListTile(contentPadding:EdgeInsets.zero,leading:Icon(Icons.delete_forever,color:Theme.of(context).colorScheme.error),
          title:const Text('Erase local ledger'),subtitle:const Text('Transactions, budgets and learned rules'),onTap:busy?null:erase),
      ])),
      const SizedBox(height:18),muted(context,'SpendMind AI · MVP 0.1.0\nNo payments, transfers or remote LLM calls. Gmail sync and model download are the only intended network features.'),
    ]);
  }
  Future<void> run(Future<void> Function() job,String failure,{String? success}) async{
    setState(()=>busy=true);
    try{await job();if(mounted&&success!=null)notify(context,success);}
    catch(_){if(mounted)notify(context,failure);}
    finally{if(mounted)setState((){busy=false;progress=null;});}
  }
  Future<void> download() async{
    final approved=await confirm(context,'Download from Hugging Face?','Accept the Gemma license at huggingface.co/litert-community/Gemma3-1B-IT first. The model is downloaded from a pinned repository revision. A read-only access token is used for the download; enter it on the next screen. Use Wi-Fi and leave extra storage available.');
    if(!approved||!mounted)return;
    final token=await askText(context,'Hugging Face read token','hf_…',secret:true);
    if(token==null||token.isEmpty||!mounted)return;
    await run(()=>widget.engine.download(token,(p){if(mounted)setState(()=>progress=p);}),
      'Download failed. Check license acceptance, token, disk space and network.',success:'Gemma installed.');
  }
  Future<void> importModel() async{
    await run(()async{
      final picked=await FilePicker.platform.pickFiles(type:FileType.any,withData:false);
      final file=picked?.files.single.path;if(file==null||!mounted)return;
      final hash=await askText(context,'Trusted SHA-256','64 hexadecimal characters');
      if(hash==null)return;
      await widget.engine.importModel(file,hash);
    },'Model import failed. Verify the file format, checksum and available storage.');
    try{await FilePicker.platform.clearTemporaryFiles();}catch(_){}
  }
  Future<void> removeModel() async{
    if(await confirm(context,'Remove Gemma?','The finance dashboard and rule-based assistant will still work.')){
      if(mounted)await run(widget.engine.remove,'Could not remove model.',success:'Model removed.');
    }
  }
  Future<void> test()=>run(()async{
    final output=await widget.engine.generate('Reply only with the word READY.');
    if(output.trim().isEmpty)throw StateError('Empty inference result');
  },'Local inference failed. Check device support and memory.',success:'Local generation returned a response.');
  Future<void> disconnect() async{
    if(await confirm(context,'Disconnect Gmail?','This revokes your Google connection. Existing ledger entries are not erased.')){
      if(mounted)await run(widget.gmail.disconnect,'Could not disconnect Gmail. Revoke consent in Google Account settings.',success:'Gmail disconnected.');
    }
  }
  Future<void> erase() async{
    if(await confirm(context,'Erase the encrypted ledger?','All imported and demo entries, budgets and category rules will be removed from the local database. Original bank files, Google authorization and the model remain.')){
      if(!mounted)return;
      final cubit=context.read<LedgerCubit>();
      await run(cubit.clear,'Could not clear ledger.',success:'Ledger cleared.');
    }
  }
  Future<void> changeLock(bool value) async{
    await run(()async{
      final auth=LocalAuthentication();
      if(!await auth.isDeviceSupported()&&!await auth.canCheckBiometrics)throw StateError('No device authentication');
      if(!await auth.authenticate(localizedReason:'Confirm change to SpendMind app protection'))throw StateError('Authentication cancelled');
      const secure=FlutterSecureStorage();
      await secure.write(key:'lock-at-launch',value:value?'yes':'no');
      widget.onLockPreference(value);
    },'Device authentication did not complete.');
  }
}
