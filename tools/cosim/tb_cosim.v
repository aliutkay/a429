// -----------------------------------------------------------------------------
// Dosya : tb_cosim.v
// Blok  : RTL eş-simülasyon testbench'i
//
// Görev:
//   Python uygulamasının (a429/cosim.py, CosimClient) gerçek arinc429_ip RTL'ini
//   Icarus Verilog veya Verilator üzerinde sürmesini sağlar. Uygulama karta
//   bağlıymış gibi register okur / yazar; ARINC hattı RTL içinde modellenir.
//
// Çalışma:
//   * Satır tabanlı komut protokolü (Python -> testbench, yanıt testbench -> Python):
//       W <off_hex> <val_hex>  -> "K"           AXI4-Lite yazma
//       R <off_hex>            -> "D <hex>"     AXI4-Lite okuma
//       T <clk_dec>            -> "K"           clock'u verilen sayıda ilerlet
//       M <rx_dec> <mod_dec>   -> "K"           RX hat bağlantısı: 0 loopback, 1 açık (00),
//                                               2 ters (boşta 11), 3 A/B ters
//       Q                      -> simülasyon biter
//     Başlangıçta "READY <NRX>" gönderilir; tanınmayan komuta "E" yanıtı verilir.
//   * Taşıma: +CMD=<yol> +RSP=<yol> ile isimli FIFO (Linux / macOS) veya +STDIO
//     ile sürecin stdin / stdout'u (Windows; işletim sisteminden bağımsız).
//   * Zaman yalnızca komutlarla ilerler: AXI erişimleri ve T komutu clock
//     kenarlarını tüketir; komut gelmezken simülasyon bekler.
//   * TX hattı hem TX BIT alıcısına hem de (mode'a göre) RX alıcılarına
//     bağlanır; mode ile kablo arızaları (açık, ters, A/B ters) modellenir.
// -----------------------------------------------------------------------------
`timescale 1ns/1ps
module tb_cosim;
  parameter NRX = 1;
  reg clk = 0, rstn = 0; always #10 clk = ~clk;          // 50 MHz IP clock'u, aktif-düşük reset
  reg [31:0] awaddr = 0, wdata = 0, araddr = 0; reg awvalid = 0, wvalid = 0, arvalid = 0;
  // Paketli AXI4-Lite istek vektörü (arinc429_axil_pk düzeni); BREADY / RREADY sürekli '1'
  wire [110:0] req = {awaddr, 3'b0, awvalid, wdata, 4'hF, wvalid, 1'b1, araddr, 3'b0, arvalid, 1'b1};
  wire [40:0] rsp; wire [31:0] rdata = rsp[34:3];
  wire txh, txl, slp;
  reg [1:0] mode [0:NRX-1];       // RX kanalı başına hat bağlantı modu (M komutu)
  reg [NRX-1:0] rh, rl;           // RX alıcılarına giden hat seviyeleri
  integer k;
  // Hat modeli: TX hattını moda göre her RX alıcısına bağla
  always @* for (k = 0; k < NRX; k = k + 1) case (mode[k])
      2'd0: begin rh[k] = txh;  rl[k] = txl;  end
      2'd1: begin rh[k] = 1'b0; rl[k] = 1'b0; end
      2'd2: begin rh[k] = ~txh; rl[k] = ~txl; end
      default: begin rh[k] = txl; rl[k] = txh; end
    endcase

  arinc429_ip dut(.S_AXI_ACLK(clk), .S_AXI_ARESETN(rstn), .SLAVE_AXI_REQ(req), .SLAVE_AXI_RSP(rsp),
    .tx_high(txh), .tx_low(txl), .tx_slp(slp), .txbit_rx_high(txh), .txbit_rx_low(txl),
    .rx_high(rh), .rx_low(rl));

  // AXI4-Lite okuma: AR kanalı el sıkışması, sonra R kanalından veriyi al
  task rd(input [31:0] a, output [31:0] d); begin
    @(negedge clk) araddr = a; arvalid = 1; @(posedge clk); while (!rsp[35]) @(posedge clk);
    @(negedge clk) arvalid = 0; while (!rsp[0]) @(posedge clk); d = rdata; @(negedge clk); end endtask
  // AXI4-Lite yazma: AW + W kanalları birlikte, sonra B yanıtını bekle
  task wr(input [31:0] a, input [31:0] d); begin
    @(negedge clk) awaddr = a; wdata = d; awvalid = 1; wvalid = 1; @(posedge clk);
    while (!(rsp[40] && rsp[39])) @(posedge clk);
    @(negedge clk) awvalid = 0; wvalid = 0; while (!rsp[36]) @(posedge clk); @(negedge clk); end endtask

  integer fc, fr, n, i; reg [8*4-1:0] cmd; reg [31:0] a, v; reg [8*512-1:0] cpath, rpath;
  initial begin
    for (i = 0; i < NRX; i = i + 1) mode[i] = 0;
    if ($test$plusargs("STDIO")) begin
      fc = 32'h8000_0000;                        // STDIN
      fr = 32'h8000_0001;                        // STDOUT
    end else begin
      if (!$value$plusargs("CMD=%s", cpath)) cpath = "cmd.fifo";
      if (!$value$plusargs("RSP=%s", rpath)) rpath = "rsp.fifo";
      fr = $fopen(rpath, "w");
      fc = $fopen(cpath, "r");
    end
    // Reset'i bırak, hazır olduğunu bildir ve komut döngüsüne gir
    repeat (5) @(posedge clk); rstn = 1; repeat (5) @(posedge clk);
    $fdisplay(fr, "READY %0d", NRX); $fflush(fr);
    forever begin
      n = $fscanf(fc, "%s", cmd);
      if (n != 1) $finish;
      case (cmd[7:0])
        "W": begin n = $fscanf(fc, "%h %h", a, v); wr(a, v); $fdisplay(fr, "K"); end
        "R": begin n = $fscanf(fc, "%h", a); rd(a, v); $fdisplay(fr, "D %h", v); end
        "T": begin n = $fscanf(fc, "%d", v); repeat (v) @(posedge clk); $fdisplay(fr, "K"); end
        "M": begin n = $fscanf(fc, "%d %d", a, v); mode[a] = v[1:0]; @(posedge clk); $fdisplay(fr, "K"); end
        "Q": $finish;
        default: $fdisplay(fr, "E");
      endcase
      $fflush(fr);
    end
  end
endmodule
