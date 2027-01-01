package skuska;
import android.content.Intent; import android.os.*; import android.speech.*; import java.util.*;
public class Rec extends RecognitionService {
    static int n; final Handler h = new Handler(Looper.getMainLooper());
    // "!" = nič nepočul, "~" = iba priebežný text a potom chyba siete
    static final String[] V = {"Mayday kúp chlieb", "!", "~a mlieko", "na koniec týždňa", "a zavolaj Jane koniec"};
    static Bundle b(String s) { Bundle b = new Bundle(); b.putStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION, new ArrayList<>(List.of(s))); return b; }
    @Override protected void onStartListening(Intent i, Callback c) {
        createContext(new android.content.ContextParams.Builder().setNextAttributionSource(c.getCallingAttributionSource()).build());      // inak systém vráti chybu 9
        String v = V[n++ % V.length]; android.util.Log.i("FALOSNA", i.getStringExtra(RecognizerIntent.EXTRA_LANGUAGE) + " " + v);
        h.postDelayed(() -> { try { c.readyForSpeech(new Bundle()); c.rmsChanged(6);
            if (v.equals("!")) c.error(SpeechRecognizer.ERROR_SPEECH_TIMEOUT); else if (v.startsWith("~")) { c.partialResults(b(v.substring(1))); c.error(SpeechRecognizer.ERROR_NETWORK); }
            else { c.partialResults(b(v.split(" ")[0])); c.results(b(v)); } } catch (RemoteException e) {} }, 400);
    }
    @Override protected void onCancel(Callback c) {} @Override protected void onStopListening(Callback c) {}
}
