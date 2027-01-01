package sk.marv.mayday;

import android.app.PendingIntent;
import android.appwidget.*;
import android.content.*;
import android.widget.RemoteViews;

/** Tlačidlo na ploche: otvorí aplikáciu a hneď začne diktát. Samo nepočúva. */
public class Widget extends AppWidgetProvider {
    @Override public void onUpdate(Context c, AppWidgetManager m, int[] ids) {
        Intent i = new Intent(c, Okno.class).setAction(Okno.DIKTUJ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
        RemoteViews v = new RemoteViews(c.getPackageName(), R.layout.widget);
        v.setOnClickPendingIntent(R.id.widget, PendingIntent.getActivity(c, 1, i, PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE));
        m.updateAppWidget(ids, v);
    }
}
