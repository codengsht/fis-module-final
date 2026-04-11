flowchart TD
    A["🎯 Define Hypothesis"] --> B["How will my system behave under fault conditions?"]
    B --> C["📋 Create Experiment Template"]

    C --> D["🔧 Define Actions"]
    C --> E["🎯 Define Targets"]
    C --> F["🛑 Define Stop Conditions"]
    C --> G["🔐 Assign IAM Role"]
    C --> H["📊 Configure Logging\n(CloudWatch / S3)"]

    D --> I["✅ Template Ready"]
    E --> I
    F --> I
    G --> I
    H --> I

    I --> J["▶️ Start Experiment"]

    J --> K["🔄 Experiment Running"]

    K --> L["📈 Monitor Progress & Status"]
    K --> M{"Stop Condition\nTriggered?"}

    M -- Yes --> N["⏹️ Experiment Stopped\n(Rollback Actions)"]
    M -- No --> O{"All Actions\nCompleted?"}

    O -- No --> K
    O -- Yes --> P["✅ Experiment Completed"]

    N --> Q["📝 Analyze Results"]
    P --> Q

    Q --> R["🔁 Refine & Iterate"]
    R --> A

    style A fill:#232f3e,color:#ff9900,stroke:#ff9900
    style C fill:#232f3e,color:#ff9900,stroke:#ff9900
    style J fill:#1b660f,color:#fff,stroke:#1b660f
    style K fill:#0073bb,color:#fff,stroke:#0073bb
    style N fill:#d13212,color:#fff,stroke:#d13212
    style P fill:#1b660f,color:#fff,stroke:#1b660f
    style Q fill:#232f3e,color:#ff9900,stroke:#ff9900
