{ lib, ... }:
let
  portList = lib.types.listOf (lib.types.ints.between 1 65535);
in
{
  options.custom.devForwarding = {
    hostnamePorts = lib.mkOption {
      type = portList;
      default = [
        3000
        3001
        3002
        3003
        4000
        4001
        4002
        4003
        4004
        4005
        4006
        4100
        4101
        4102
        4103
        4104
        4200
        4201
        4202
        4203
        4204
        4300
        4301
        4302
        4303
        4304
        4400
        4401
        4402
        4403
        4404
        4321
        5173
        5174
        8000
        8080
        8787
        8888
      ];
      description = "Dev ports forwarded to the remote hostname.";
    };

    localhostPorts = lib.mkOption {
      type = portList;
      default = [ 3118 ];
      description = "Dev ports forwarded to 127.0.0.1 on the remote. Takes precedence over hostnamePorts.";
    };
  };
}
