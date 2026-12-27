rec {
  names = [
    "umbriel"
  ];

  # wayland-sessions .desktop Name= values for noctalia-greeter --session
  greeterSession = desktop:
    {
      umbriel = "Umbriel";
    }
    .${
      desktop
    };
}
