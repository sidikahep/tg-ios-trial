import SwiftUI
import PuzzleBoxCore

struct GameSettingsView: View {
    @Bindable var store: TrialStore

    var body: some View {
        NavigationStack {
            List {
                Section {
                    toggle("Бессмертие", $store.ultras.immortal)
                    toggle("Лунная тяжесть", $store.ultras.moonGravity)
                    toggle("Суперсцепление", $store.ultras.superGrip)
                    toggle("Мощный мотор", $store.ultras.powerMotor)
                    toggle("Медленный ход", $store.ultras.slowMotion)
                    toggle("Весь парк", $store.ultras.allPark)
                    toggle("След призрака", $store.ultras.ghostTrace)
                } header: {
                    Text("Трейнер")
                } footer: {
                    Text("Ультрафункции, которые меняют силы, не записывают рекорд. Генерация трасс их не использует.")
                }
            }
            .navigationTitle("Настройки")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func toggle(_ title: String, _ value: Binding<Bool>) -> some View {
        Toggle(title, isOn: Binding(
            get: { value.wrappedValue },
            set: { newValue in
                value.wrappedValue = newValue
                store.saveUltras()
            }
        ))
    }
}
