package skuska;
import android.content.Intent; import android.speech.RecognitionService;
public class Cudzia extends RecognitionService {
    @Override public void onCreate() { super.onCreate(); android.util.Log.e("FALOSNA", "CUDZIA SLUZBA ZAVOLANA"); }
    @Override protected void onStartListening(Intent i, Callback c) { android.util.Log.e("FALOSNA", "CUDZIA SLUZBA DOSTALA ZVUK"); }
    @Override protected void onCancel(Callback c) {} @Override protected void onStopListening(Callback c) {}
}
