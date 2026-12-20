# Lenkrad- und Pedalsteuerung

Die Steuerung unterstützt weiterhin WASD/Pfeiltasten und zusätzlich einen generischen DirectInput-/XInput-Joypad- oder Lenkrad-Eingang. Die Achsen sind im `Kart`-Node im Inspector konfigurierbar.

## Standardbelegung
- Steering: `JOY_AXIS_LEFT_X` (Achse 0). Positive Hardwarebewegung nach rechts wird auf die interne Rechtslenkung abgebildet.
- Gas: `JOY_AXIS_TRIGGER_RIGHT` (Achse 5).
- Bremse: `JOY_AXIS_TRIGGER_LEFT` (Achse 4).
- Controller-ID `-1`: erster verbundener Controller.
- Trigger-Ruhewert `0.0`: Standard für Trigger-Achsen mit Wertebereich 0…1. Wenn der Treiber ungedrückt `-1.0` meldet, im Inspector den Ruhewert auf `-1.0` setzen.

## Kalibrierung
1. Lenkrad im Treiber zentrieren und den vollen Lenkwinkel kalibrieren.
2. In Godot den `Kart`-Node auswählen und prüfen, ob Steering-Achse sowie Gas-/Bremsachsen auf die Hardware passen.
3. Bei falscher Richtung die Achse im Treiber invertieren oder die Zuordnung anpassen.
4. Falls die Pedale nicht auf Achse 5/4 liegen, die exportierten Achsnummern ändern.
5. `wheel_steering_deadzone` klein halten (Standard 0.025); bei Zittern leicht erhöhen.

Die Standard-Achsnummern sind ein generischer Startpunkt, keine bestätigte Geräte-Messung für jedes Lenkrad-/Treiberprofil.
