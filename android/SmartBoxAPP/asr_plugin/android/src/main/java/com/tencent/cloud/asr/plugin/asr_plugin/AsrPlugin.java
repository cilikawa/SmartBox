package com.tencent.cloud.asr.plugin.asr_plugin;

import android.Manifest;
import android.app.Activity;
import android.content.pm.PackageManager;
import android.os.Build;

import androidx.annotation.NonNull;
import androidx.core.app.ActivityCompat;

import com.tencent.aai.AAIClient;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.Random;
import java.util.Map;
import java.util.HashMap;

import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.embedding.engine.plugins.activity.ActivityAware;
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;
import io.flutter.plugin.common.MethodChannel.MethodCallHandler;
import io.flutter.plugin.common.MethodChannel.Result;

/** AsrPlugin */
public class AsrPlugin implements FlutterPlugin, MethodCallHandler, ActivityAware {
  /// The MethodChannel that will the communication between Flutter and native Android
  ///
  /// This local reference serves to register the plugin with the Flutter Engine and unregister it
  /// when the Flutter Engine is detached from the Activity
  private MethodChannel channel;
  private ArrayList<Object> instance_mgr = new ArrayList<>();
  private Activity activity;

  @Override
  public void onAttachedToEngine(@NonNull FlutterPluginBinding flutterPluginBinding) {
    channel = new MethodChannel(flutterPluginBinding.getBinaryMessenger(), "asr_plugin");
    channel.setMethodCallHandler(this);
  }

  @Override
  public void onMethodCall(@NonNull MethodCall call, @NonNull Result result) {
    if (call.method.equals("ASRController.new")) {
      ASRControllerConfig config = new ASRControllerConfig();
      config.appID = toInt(call.argument("appID"));
      config.projectID = toInt(call.argument("projectID"));
      config.secretID = call.argument("secretID");
      config.secretKey = call.argument("secretKey");
      config.token = call.argument("token");
      config.engine_model_type = call.argument("engine_model_type");
      config.filter_dirty = toInt(call.argument("filter_dirty"));
      config.filter_modal = toInt(call.argument("filter_modal"));
      config.filter_punc = toInt(call.argument("filter_punc"));
      config.convert_num_mode = toInt(call.argument("convert_num_mode"));
      config.hotword_id = call.argument("hotword_id");
      config.customization_id = call.argument("customization_id");
      config.vad_silence_time = toInt(call.argument("vad_silence_time"));
      config.needvad = toInt(call.argument("needvad"));
      config.word_info = toInt(call.argument("word_info"));
      config.reinforce_hotword = toInt(call.argument("reinforce_hotword"));
      Number noise = (Number) call.argument("noise_threshold");
      if (noise != null) {
        config.noise_threshold = noise.floatValue();
      }

      config.is_compress = call.argument("is_compress");
      config.silence_detect = call.argument("silence_detect");
      config.silence_detect_duration = toInt(call.argument("silence_detect_duration"));
      config.is_save_audio_file = call.argument("is_save_audio_file");
      config.audio_file_path = call.argument("audio_file_path");
      if (call.hasArgument("customParams")) {
        Map<String, Object> customParams = call.argument("customParams");
        if (customParams != null) {
          config.setCustomParams(customParams);
        }
      }
      
      try {
        ASRController obj = new ASRController(activity, config);
        instance_mgr.add(obj);
        int id = instance_mgr.size() - 1;
        result.success(id);
      } catch (Exception e) {
        e.printStackTrace();
        result.error(e.toString(), e.toString(), e);
      }
    }
    else if(call.method.equals("ASRController.setObserver")){
      int id = toInt(call.argument("id"));
      ASRController controller = (ASRController) instance_mgr.get(id);
      if(controller == null){
        result.error("No Instance", "No Instance", "No Instance");
        return;
      }
      int observer_id = toInt(call.argument("observer_id"));
      controller.setObserver(new ASRControllerObserver(observer_id, channel));
      result.success(null);
    }
    else if(call.method.equals("ASRController.setDataSource")){
      int id = toInt(call.argument("id"));
      ASRController controller = (ASRController) instance_mgr.get(id);
      if(controller == null){
        result.error("No Instance", "No Instance", "No Instance");
        return;
      }
      int datasource_id = toInt(call.argument("datasource_id"));
      controller.setDataSource(new ASRControllerDataSource(datasource_id, channel));
      result.success(null);
    }
    else if(call.method.equals("ASRController.start")){
      if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
        if(activity.checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
          activity.requestPermissions(new String[]{Manifest.permission.RECORD_AUDIO}, 1);
          result.error("没有权限", "", "");
          return;
        }
      }
      int id = toInt(call.argument("id"));
      ASRController controller = (ASRController) instance_mgr.get(id);
      if(controller == null){
        result.error("No Instance", "No Instance", "No Instance");
        return;
      }
      controller.start();
      result.success(null);
    }
    else if(call.method.equals("ASRController.cancel")){
      int id = toInt(call.argument("id"));
      ASRController controller = (ASRController) instance_mgr.get(id);
      if(controller == null){
        result.error("No Instance", "No Instance", "No Instance");
        return;
      }
      controller.cancel();
      result.success(null);
    }
    else if(call.method.equals("ASRController.stop")){
      int id = toInt(call.argument("id"));
      ASRController controller = (ASRController) instance_mgr.get(id);
      if(controller == null){
        result.error("No Instance", "No Instance", "No Instance");
        return;
      }
      controller.stop();
      result.success(null);
    }
    else if(call.method.equals("ASRController.release")){
      int id = toInt(call.argument("id"));
      ASRController controller = (ASRController) instance_mgr.get(id);
      if(controller == null){
        result.error("No Instance", "No Instance", "No Instance");
        return;
      }
      controller.stop();
      instance_mgr.set(id, null);
      result.success(null);
    }
    else {
      result.notImplemented();
    }
  }

  private int toInt(Object value) {
    if (value == null) return 0;
    if (value instanceof Number) {
      return ((Number) value).intValue();
    }
    try {
      return Integer.parseInt(String.valueOf(value));
    } catch (Exception e) {
      return 0;
    }
  }

  @Override
  public void onDetachedFromEngine(@NonNull FlutterPluginBinding binding) {
    channel.setMethodCallHandler(null);
  }

  @Override
  public void onAttachedToActivity(@NonNull ActivityPluginBinding binding) {
    activity = binding.getActivity();
  }

  @Override
  public void onDetachedFromActivityForConfigChanges() {

  }

  @Override
  public void onReattachedToActivityForConfigChanges(@NonNull ActivityPluginBinding binding) {
    activity = binding.getActivity();
  }

  @Override
  public void onDetachedFromActivity() {

  }
}
