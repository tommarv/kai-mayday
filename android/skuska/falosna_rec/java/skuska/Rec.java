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
    /** settings put global skuska_rec je|stiahne|stahuje|nie */
    String rezim() { String r = android.provider.Settings.Global.getString(getContentResolver(), "skuska_rec"); return r == null ? "je" : r; }
    @Override public void onCheckRecognitionSupport(Intent i, android.content.AttributionSource a, SupportCallback c) { podpora(c); }
    @Override public void onCheckRecognitionSupport(Intent i, SupportCallback c) { podpora(c); }
    void podpora(SupportCallback c) {
        String r = rezim(); android.util.Log.i("FALOSNA", "PODPORA " + r); RecognitionSupport.Builder b = new RecognitionSupport.Builder().addInstalledOnDeviceLanguage("en-US").addSupportedOnDeviceLanguage("de-DE").addOnlineLanguage("sk-SK");
        if (r.equals("je")) b.addInstalledOnDeviceLanguage("sk-SK"); if (r.equals("stahuje")) b.addPendingOnDeviceLanguage("sk-SK"); if (r.equals("stiahne")) b.addSupportedOnDeviceLanguage("sk-SK"); c.onSupportResult(b.build());
    }
    @Override public void onTriggerModelDownload(Intent i, android.content.AttributionSource a, ModelDownloadListener l) {
        android.util.Log.i("FALOSNA", "STAHUJEM " + i.getStringExtra(RecognizerIntent.EXTRA_LANGUAGE)); l.onProgress(40); h.postDelayed(l::onSuccess, 2500);
    }
    @Override protected void onCancel(Callback c) {} @Override protected void onStopListening(Callback c) {}
}
