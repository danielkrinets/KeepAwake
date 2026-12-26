import SwiftUI

/// Schedule settings shown under the "Schedule" row.
struct ScheduleSettings: View {
    @Binding var plan: SchedulePlan

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            timeRow(L("Включать в", "Turn on at"), isOn: $plan.turnsOn, minute: $plan.onMinute)
            timeRow(L("Выключать в", "Turn off at"), isOn: $plan.turnsOff, minute: $plan.offMinute)

            HStack(spacing: 0) {
                ForEach(Self.weekdays, id: \.self) { day in
                    VStack(spacing: 3) {
                        Text(Self.name(day)).font(.system(size: 10)).foregroundStyle(.secondary)
                        Toggle(Self.name(day), isOn: Binding(
                            get: { plan.days.contains(day) },
                            set: { if $0 { plan.days.insert(day) } else { plan.days.remove(day) } }))
                            .toggleStyle(.checkbox)
                            .labelsHidden()
                    }
                    .frame(maxWidth: .infinity)
                }
            }

            if plan.turnsOn && plan.turnsOff && plan.offMinute <= plan.onMinute {
                note(L("Выключение — на следующее утро.", "Turns off the next morning."))
            }
            if plan.turnsOn {
                note(L("Спящий Mac расписание не разбудит.", "A schedule can't wake a sleeping Mac."))
            }
        }
        .padding(.bottom, 8)
    }

    private static let weekdays = [2, 3, 4, 5, 6, 7, 1]   // Monday first

    private static func name(_ day: Int) -> String {
        let ru = ["Вс", "Пн", "Вт", "Ср", "Чт", "Пт", "Сб"]
        let en = ["Su", "Mo", "Tu", "We", "Th", "Fr", "Sa"]
        return L(ru[day - 1], en[day - 1])
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 10))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func timeRow(_ title: String, isOn: Binding<Bool>, minute: Binding<Int>) -> some View {
        let date = Binding<Date>(
            get: {
                Calendar.current.date(bySettingHour: minute.wrappedValue / 60,
                                      minute: minute.wrappedValue % 60, second: 0, of: Date()) ?? Date()
            },
            set: {
                let c = Calendar.current.dateComponents([.hour, .minute], from: $0)
                minute.wrappedValue = (c.hour ?? 0) * 60 + (c.minute ?? 0)
            })
        return HStack {
            Toggle(title, isOn: isOn)
                .toggleStyle(.checkbox)
                .font(.system(size: 12))
            Spacer()
            DatePicker(title, selection: date, displayedComponents: .hourAndMinute)
                .labelsHidden()
                .datePickerStyle(.stepperField)
                .disabled(!isOn.wrappedValue)
        }
    }
}
