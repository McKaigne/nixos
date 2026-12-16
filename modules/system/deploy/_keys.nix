{
  hostKeys = {
    hyde = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIP+4Q6NpQ37oQmPbjjPYC6vCOaB/0k4x2LCT3GkZ9Flg";
    castor = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIIGCW3MAqXQsVOKRVqlLngO8R4VTsLttGYZG+wk1k+cf";
  };
  deployKeys = {
    hyde = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIJcwEW0AMOF5pc0FJXYijMJdqbxgHzlS1545QCiSrSJw";
    castor = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINX0LseUHOz0Oi47UQAyIlWnMFFbmGY7oh7wtBNCrN/f";
  };
  # Tailnet CG-NAT/ULA IPs paired with each peer's deploy key so from= pins
  # the exact peer rather than the whole tailnet.
  tailscaleIps = {
    hyde = ["100.66.97.55" "fd7a:115c:a1e0::601:61e0"];
    castor = ["100.125.146.39" "fd7a:115c:a1e0::2134:9228"];
  };
}
