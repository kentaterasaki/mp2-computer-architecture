`timescale 1ns / 1ps

module top_tb;

// Testbench signals
logic clk;
logic RGB_R, RGB_G, RGB_B;

// Instantiate the device under test (DUT)
// Using faster parameters for simulation
top #(
    .CLK_FREQ(120000),          // 120kHz for simulation (1000x faster than real)
    .PWM_INTERVAL(120)          // Keep PWM period reasonable for simulation
) dut (
    .clk(clk),
    .RGB_R(RGB_R),
    .RGB_G(RGB_G), 
    .RGB_B(RGB_B)
);

// Clock generation - 120kHz simulation clock
always #4167 clk = ~clk;   // 120kHz clock (8.33us period)

// Variables to monitor internal state
logic [31:0] pwm_duty_r, pwm_duty_g, pwm_duty_b;

// PWM duty cycle calculation for analog display in GTKWave
// This creates the waveforms the assignment asks for
logic [31:0] pwm_window_counter = 0;
logic [31:0] r_on_count = 0, g_on_count = 0, b_on_count = 0;
parameter PWM_WINDOW = 120; // Sample window size (matches PWM_INTERVAL)

always_ff @(posedge clk) begin
    if (pwm_window_counter < PWM_WINDOW - 1) begin
        pwm_window_counter <= pwm_window_counter + 1;
        // Count how many cycles each LED is on (remember inverted logic: 0=ON)
        if (~RGB_R) r_on_count <= r_on_count + 1;  
        if (~RGB_G) g_on_count <= g_on_count + 1;
        if (~RGB_B) b_on_count <= b_on_count + 1;
    end else begin
        // Calculate duty cycles as percentages
        pwm_window_counter <= 0;
        pwm_duty_r <= (r_on_count * 100) / PWM_WINDOW;
        pwm_duty_g <= (g_on_count * 100) / PWM_WINDOW;
        pwm_duty_b <= (b_on_count * 100) / PWM_WINDOW;
        r_on_count <= 0;
        g_on_count <= 0; 
        b_on_count <= 0;
    end
end

// Simulation control
initial begin
    // Initialize signals
    clk = 0;
    
    // Run simulation long enough to see at least one complete cycle
    // At 120kHz, COLOR_DURATION = 120000/6 = 20000 cycles per color
    // Full cycle = 6 * 20000 = 120000 cycles
    // Run for 150000 cycles to see more than one full cycle
    #1250000000; // 1.25 seconds simulation time
    
    $finish;
end

// Generate VCD file for GTKWave
initial begin
    $dumpfile("top.vcd");
    $dumpvars(0, top_tb);
end

endmodule