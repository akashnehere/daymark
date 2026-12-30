# DayMark — Architecture & Design Documentation

> **Build your everyday. Local first.**  
> 100% Native iOS habit tracker combining **ChatGPT's OLED black + `#C4F36B` lime aesthetic** with **restrained iOS-native SwiftUI simplicity and widget-first ergonomics**.

## Document Index

| Document | Purpose |
| --- | --- |
| [HLD.md](./HLD.md) | High-Level Design: system boundaries, container architecture, and component interactions |
| [LLD.md](./LLD.md) | Low-Level Design: Swift modules, `DaymarkCore` engines, SQLite repository, `DaymarkStore`, `ReminderScheduler`, and `WidgetKit` internals |
| [WIREFRAMES.md](./WIREFRAMES.md) | Structural Wireframes: layout hierarchy, spacing, hit targets, and widget structures |
| [UI_MOCKUPS.md](./UI_MOCKUPS.md) | Visual UI Mockups: OLED dark and clean light UI system with SVG screen and widget previews |
| [APPLICATION_FLOW.md](./APPLICATION_FLOW.md) | Application Flow: navigation graph, deep links, widget entry points, and habit log state transitions |
| [ERD.md](./ERD.md) | Entity-Relationship Diagram: SQLite schema, foreign keys, indexes, DDL, and App Group `UserDefaults` keys |
| [SEQUENCE_DIAGRAMS.md](./SEQUENCE_DIAGRAMS.md) | Sequence Diagrams: 6 end-to-end runtime interactions (app, widget intents, midnight rollover, reminders, backup) |
| [ADR.md](./ADR.md) | Architecture Decision Records: rationale for native iOS, theme synthesis, App Group SQLite, derived streaks, local date keys, and `DaymarkCore` |
| [SPEC.md](./SPEC.md) | Master Product & Technical Specification |
| [CODING_GUIDELINES.md](./CODING_GUIDELINES.md) | SwiftUI & Swift coding guidelines following clean iOS-native conventions |
| [IMPLEMENTATION_PLAN.md](./IMPLEMENTATION_PLAN.md) | Phased engineering roadmap (Phase 0 – Phase 5) |
| [APP_STORE_PUBLISHING.md](./APP_STORE_PUBLISHING.md) | App Store Connect checklist: signing, Privacy Manifests, Export Compliance, Review notes, and release steps |
