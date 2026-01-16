import SwiftUI
import AVFoundation
import AudioToolbox
import CoreLocation

// ContentView is the main screen for VibeTrigger.
// It controls:
// - Your Trigger ID
// - Alert mode (sound / vibration / both / silent)
// - Friends list (name + Trigger ID)
// - Recording & playing anthems per friend
// - Proximity sensitivity (Near / Medium / Far)
// - Reacting to Bluetooth detections via BluetoothPresenceDelegate

struct ContentView: View, BluetoothPresenceDelegate {

    // MARK: - Persistent settings

    @AppStorage("alertMode") private var alertMode: String = "sound"
    @AppStorage("triggerID") private var triggerID: String = ""

    // MARK: - State

    @State private var tempTriggerID: String = ""

    @State private var newFriendName: String = ""
    @State private var newFriendTriggerID: String = ""

    @State private var recordingFriendID: String? = nil
    @State private var player: AVAudioPlayer?

    // MARK: - Managers

    @StateObject private var recorder = AudioRecorder()
    @StateObject private var btManager = BluetoothManager()
    @StateObject private var locationManager = LocationManager()
    @StateObject private var friendManager = FriendManager()

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {

                    // Title
                    Text("VibeTrigger")
                        .font(.largeTitle.bold())
                        .padding(.top, 8)

                    // MARK: Trigger ID section
                    triggerIDSection

                    // MARK: Alert mode (sound / vibration / both / silent)
                    alertModeSection

                    // MARK: Proximity sensitivity (Near / Medium / Far)
                    proximitySection

                    // MARK: Add friend UI
                    addFriendSection

                    // MARK: Friends list UI
                    friendsListSection

                    // MARK: Nearby trigger IDs from Bluetooth (debug / manual play)
                    nearbyIDsSection

                    Spacer()
                }
                .padding(.vertical)
            }
            .navigationBarHidden(true)
            .onAppear {
                // Wire Bluetooth manager
                btManager.delegate = self
                btManager.friendManager = friendManager

                // Start location (we can make this smarter later)
                locationManager.startMonitoring()

                // Start/refresh advertising with current Trigger ID
                btManager.refreshAdvertising()

                // Initialize tempTriggerID for editing if needed
                if !triggerID.isEmpty {
                    tempTriggerID = triggerID
                }
            }
            .onChange(of: triggerID, initial: false) { _, _ in
                // Keep BLE advertising synced with your current ID
                btManager.refreshAdvertising()
            }
        }
    }

    // MARK: - Sections

    private var triggerIDSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Your Trigger ID")
                .font(.headline)

            if triggerID.isEmpty {
                TextField("Set your Trigger ID (e.g. @milton)", text: $tempTriggerID)
                    .textInputAutocapitalization(.never)
                    .disableAutocorrection(true)
                    .padding()
                    .background(Color.yellow.opacity(0.2))
                    .cornerRadius(10)

                Button("Save Trigger ID") {
                    let trimmed = tempTriggerID.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmed.isEmpty else { return }
                    triggerID = trimmed
                }
                .padding(.top, 4)
            } else {
                Text(triggerID)
                    .font(.subheadline)
                    .foregroundColor(.gray)

                Button("Edit Trigger ID") {
                    tempTriggerID = triggerID
                    triggerID = ""
                }
                .padding(.top, 4)
            }

            Text("This is the ID your phone broadcasts over Bluetooth so other VibeTrigger users can set anthems for you.")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(.horizontal)
    }

    private var alertModeSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Arrival Alert")
                .font(.headline)

            Picker("Arrival Alert", selection: $alertMode) {
                Text("Sound").tag("sound")
                Text("Vibration").tag("vibration")
                Text("Silent").tag("silent")
                Text("Both").tag("both")
            }
            .pickerStyle(SegmentedPickerStyle())

            Text("Controls what happens when a friend is detected nearby: play their anthem, vibrate, or both.")
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(.horizontal)
    }

    private var proximitySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Proximity Sensitivity")
                .font(.headline)

            Picker("Proximity", selection: $friendManager.proximitySetting) {
                ForEach(ProximitySetting.allCases) { setting in
                    Text(label(for: setting)).tag(setting)
                }
            }
            .pickerStyle(SegmentedPickerStyle())

            Text(proximityDescription(for: friendManager.proximitySetting))
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(.horizontal)
    }

    private var addFriendSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Friends to Watch For")
                .font(.headline)

            Text("Add people whose Trigger IDs you care about. When their phone is near you, we’ll play their anthem.")
                .font(.caption)
                .foregroundColor(.secondary)

            TextField("Friend's name (e.g. Bobby)", text: $newFriendName)
                .textInputAutocapitalization(.words)
                .padding(8)
                .background(Color.gray.opacity(0.15))
                .cornerRadius(8)

            TextField("Friend's Trigger ID (e.g. @bobby)", text: $newFriendTriggerID)
                .textInputAutocapitalization(.never)
                .disableAutocorrection(true)
                .padding(8)
                .background(Color.gray.opacity(0.15))
                .cornerRadius(8)

            Button("Add Friend") {
                addFriend()
            }
            .padding(.top, 4)
        }
        .padding(.horizontal)
    }

    private var friendsListSection: some View {
        Group {
            if !friendManager.friends.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Your Friends")
                        .font(.headline)

                    ForEach($friendManager.friends) { $friend in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(friend.name)
                                        .font(.body.bold())
                                    Text(friend.triggerID)
                                        .font(.caption)
                                        .foregroundColor(.gray)
                                }
                                Spacer()
                            }

                            // Alert toggles (proximity / city / country)
                            HStack {
                                Toggle("Proximity", isOn: $friend.proximityAlert)
                                    .font(.caption)

                                Toggle("City", isOn: $friend.cityAlert)
                                    .font(.caption)

                                Toggle("Country", isOn: $friend.countryAlert)
                                    .font(.caption)
                            }
                            .toggleStyle(SwitchToggleStyle(tint: .blue))

                            // Recording / playback / test buttons
                            let isRecordingThisFriend = (recordingFriendID == friend.id) && recorder.isRecording

                            HStack(spacing: 12) {
                                Button(isRecordingThisFriend ? "Stop Recording" : "Record Anthem") {
                                    handleRecordTap(for: friend)
                                }
                                .padding(6)
                                .frame(maxWidth: .infinity)
                                .background(isRecordingThisFriend ? Color.red : Color.green)
                                .foregroundColor(.white)
                                .cornerRadius(8)
                                .font(.caption)

                                Button("Play") {
                                    playRecording(forKey: friend.triggerID)
                                }
                                .padding(6)
                                .frame(maxWidth: .infinity)
                                .background(Color.purple)
                                .foregroundColor(.white)
                                .cornerRadius(8)
                                .font(.caption)

                                Button("Test Alert") {
                                    triggerAlert(forKey: friend.triggerID)
                                }
                                .padding(6)
                                .frame(maxWidth: .infinity)
                                .background(Color.blue)
                                .foregroundColor(.white)
                                .cornerRadius(8)
                                .font(.caption)
                            }
                        }
                        .padding(.vertical, 6)

                        Divider()
                    }
                }
                .padding(.horizontal)
            }
        }
    }

    private var nearbyIDsSection: some View {
        Group {
            if !btManager.nearbyIDs.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Nearby Trigger IDs (Bluetooth)")
                        .font(.headline)

                    ForEach(btManager.nearbyIDs, id: \.self) { id in
                        HStack {
                            Text(id)
                            Spacer()
                            Button("Play") {
                                // Try to play if we have a matching recording for this Trigger ID
                                playRecording(forKey: id)
                            }
                            .font(.caption)
                        }
                    }

                    Text("This shows raw Trigger IDs detected over Bluetooth. If one matches a friend, their anthem can play automatically.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal)
            }
        }
    }

    // MARK: - Helpers: Proximity labels

    private func label(for setting: ProximitySetting) -> String {
        switch setting {
        case .near: return "Near"
        case .medium: return "Medium"
        case .far: return "Far"
        }
    }

    private func proximityDescription(for setting: ProximitySetting) -> String {
        switch setting {
        case .near:
            return "Triggers only when their phone is very close (a few tables away)."
        case .medium:
            return "Good for restaurants and rooms — alerts when they’re in your area."
        case .far:
            return "Triggers on any detection in range — best for open spaces."
        }
    }

    // MARK: - Friend management

    private func addFriend() {
        let name = newFriendName.trimmingCharacters(in: .whitespacesAndNewlines)
        let id = newFriendTriggerID.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !name.isEmpty, !id.isEmpty else { return }

        // Avoid duplicate Trigger IDs
        guard !friendManager.friends.contains(where: { $0.triggerID == id }) else {
            print("Friend with this Trigger ID already exists.")
            return
        }

        friendManager.addFriend(name: name, triggerID: id)
        newFriendName = ""
        newFriendTriggerID = ""
    }

    private func handleRecordTap(for friend: Friend) {
        if recorder.isRecording, recordingFriendID == friend.id {
            // Stop current recording for this friend
            recorder.stopRecording()
            recordingFriendID = nil
        } else {
            // Stop any existing recording
            if recorder.isRecording {
                recorder.stopRecording()
            }
            recorder.startRecording(for: friend.triggerID)
            recordingFriendID = friend.id
        }
    }

    // MARK: - BluetoothPresenceDelegate

    func didDetectFriend(_ friend: Friend) {
        print("✅ Detected friend \(friend.name) (\(friend.triggerID))")

        // Only trigger if proximity alerts are enabled for this friend
        guard friend.proximityAlert else {
            print("Proximity alerts disabled for this friend.")
            return
        }

        // Optional location gating
        if !locationManager.isInTargetRange {
            print("Detected \(friend.name) but not in target range.")
            return
        }

        triggerAlert(forKey: friend.triggerID)
    }

    // MARK: - Alerts / Sound / Vibrate

    private func triggerAlert(forKey key: String) {
        switch alertMode {
        case "sound":
            playRecording(forKey: key)
        case "vibration":
            vibrate()
        case "both":
            playRecording(forKey: key)
            vibrate()
        default:
            break
        }
    }

    private func playRecording(forKey key: String) {
        let url = recorder.getFileURL(for: key)
        print("Trying to play file at: \(url.path)")

        guard FileManager.default.fileExists(atPath: url.path) else {
            print("No recording found for key: \(key)")
            return
        }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default)
            try session.overrideOutputAudioPort(.speaker)
            try session.setActive(true)

            player = try AVAudioPlayer(contentsOf: url)
            player?.prepareToPlay()
            player?.play()

            print("Playback started: \(player?.isPlaying == true ? "✅" : "❌")")
        } catch {
            print("Playback failed: \(error.localizedDescription)")
        }
    }

    private func vibrate() {
        AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
    }
}
