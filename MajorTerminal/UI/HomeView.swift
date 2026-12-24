import SwiftUI

struct SplashView: View {
    @EnvironmentObject var store: AppStore
    var body: some View {
        ZStack {
            MT.bg.ignoresSafeArea()
            VStack(spacing: 22) {
                Spacer()
                ZStack {
                    RoundedRectangle(cornerRadius: 24)
                        .fill(MT.surface)
                        .frame(width: 96, height: 96)
                        .overlay(RoundedRectangle(cornerRadius: 24).stroke(MT.borderStrong, lineWidth: 1.5))
                    Text(">_")
                        .font(MT.mono(40, weight: .bold))
                        .foregroundColor(MT.primary)
                }
                VStack(spacing: 6) {
                    Text("MAJOR")
                        .font(MT.mono(32, weight: .black))
                        .foregroundColor(MT.primary)
                    Text("TERMINAL")
                        .font(MT.mono(22, weight: .semibold))
                        .tracking(4)
                        .foregroundColor(MT.muted)
                }
                Text("بيئة تطوير وطرفية احترافية على iOS\nبمساعد ذكي واحد: MAJOR")
                    .font(.subheadline)
                    .multilineTextAlignment(.center)
                    .foregroundColor(MT.muted)
                Spacer()
                Button {
                    withAnimation(.easeInOut(duration: 0.25)) { store.showSplash = false }
                } label: {
                    HStack {
                        Text("ابدأ الآن")
                            .font(.headline.weight(.bold))
                        Image(systemName: "arrow.left")
                    }
                    .foregroundColor(MT.onPrimary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(MT.primary)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .padding(.horizontal, 28)
                .padding(.bottom, 30)
            }
        }
    }
}

struct HomeView: View {
    @EnvironmentObject var store: AppStore
    @State private var showNewProject = false
    @State private var newName = ""
    @State private var newLang = "JavaScript / HTML"
    @State private var showToolsHub = false
    @State private var showRunDebug = false

    let langs = ["JavaScript / HTML", "Python (Remote Linux)", "Node.js (Remote Linux)", "HTML / CSS", "Bash / Linux"]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("مرحباً بك في")
                                .font(.caption)
                                .foregroundColor(MT.muted)
                            Text("MAJOR TERMINAL")
                                .font(MT.mono(20, weight: .bold))
                                .foregroundColor(MT.primary)
                            Text(store.useRemoteLinux ? "متصل بوضع Remote Linux" : "الوضع المحلي: JavaScriptCore + Workspace")
                                .font(.caption2)
                                .foregroundColor(MT.muted)
                        }
                        Spacer()
                        Text(">_")
                            .font(MT.mono(22, weight: .bold))
                            .frame(width: 50, height: 50)
                            .background(MT.surfaceHigh)
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(MT.borderStrong, lineWidth: 1))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .padding(16)
                    .mtCard()

                    Button {
                        store.selectedTab = 2
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("Start Coding — ابدأ مع MAJOR")
                                    .font(.headline.weight(.bold))
                                    .foregroundColor(MT.onPrimary)
                                Text("اكتب طلبك وينشئ الملفات ويشغّلها ويفحص الأخطاء")
                                    .font(.caption)
                                    .foregroundColor(Color.black.opacity(0.68))
                            }
                            Spacer()
                            Image(systemName: "chevron.left")
                                .font(.headline.weight(.bold))
                                .foregroundColor(MT.onPrimary)
                        }
                        .padding(18)
                        .background(MT.primary)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    }

                    Text("إجراءات سريعة")
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(MT.primary)

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        quickTile("مشروع جديد", icon: "plus") { showNewProject = true }
                        quickTile("الطرفية", icon: "terminal") { store.selectedTab = 3 }
                        quickTile("تشغيل", icon: "play.fill") { showRunDebug = true }
                        quickTile("المحرر", icon: "curlybraces") { store.selectedTab = 1 }
                        quickTile("Git / SSH", icon: "server.rack") { showToolsHub = true }
                        quickTile("الإعدادات", icon: "gearshape") { store.selectedTab = 4 }
                    }

                    HStack {
                        Text("المشاريع الأخيرة")
                            .font(.subheadline.weight(.bold))
                            .foregroundColor(MT.primary)
                        Spacer()
                        Button("عرض الكل") { store.selectedTab = 1 }
                            .font(.caption)
                            .foregroundColor(MT.muted)
                    }

                    ForEach(store.projects.prefix(4)) { proj in
                        Button {
                            store.activeProjectID = proj.id
                            store.selectedTab = 1
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "folder.fill")
                                    .font(.title3)
                                    .foregroundColor(MT.primary)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(proj.name).font(MT.mono(14, weight: .bold)).foregroundColor(MT.primary)
                                    Text(proj.language).font(.caption2).foregroundColor(MT.muted)
                                }
                                Spacer()
                                if store.activeProjectID == proj.id {
                                    MTBadge(text: "نشط", inverted: true)
                                }
                            }
                            .padding(14)
                            .mtCard(radius: 12)
                        }
                    }
                }
                .padding()
            }
            .background(MT.bg.ignoresSafeArea())
            .navigationTitle("الرئيسية")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(isPresented: $showNewProject) {
                NavigationStack {
                    Form {
                        TextField("اسم المشروع (مثال: my-api)", text: $newName)
                        Picker("البيئة / اللغة", selection: $newLang) {
                            ForEach(langs, id: \.self) { Text($0).tag($0) }
                        }
                    }
                    .navigationTitle("مشروع جديد")
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("إنشاء") {
                                store.createProject(name: newName, language: newLang)
                                newName = ""
                                showNewProject = false
                                store.selectedTab = 1
                            }
                        }
                        ToolbarItem(placement: .cancellationAction) {
                            Button("إلغاء") { showNewProject = false }
                        }
                    }
                }
            }
            .sheet(isPresented: $showToolsHub) { ToolsHubView() }
            .sheet(isPresented: $showRunDebug) { RunDebugView() }
        }
    }

    private func quickTile(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundColor(MT.primary)
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(MT.primary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .mtCard(radius: 12)
        }
    }
}
