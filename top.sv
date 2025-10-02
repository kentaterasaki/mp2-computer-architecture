module top(
    input logic clk, 
    output logic RGB_R,      // Red LED output (inverted logic)
    output logic RGB_G,      // Green LED output (inverted logic)  
    output logic RGB_B       // Blue LED output (inverted logic)
);

// Parameters for timing
parameter CLK_FREQ = 12_000_000;        // 12 MHz
parameter COLOR_DURATION = CLK_FREQ / 6; // 1/6 second per color (2,000,000 cycles)
parameter PWM_INTERVAL = 1200;          // CLK frequency is 12MHz, so 1,200 cycles is 100us
parameter FADE_STEPS = 100;             // Number of steps for smooth fading
parameter FADE_INTERVAL = COLOR_DURATION / FADE_STEPS; // How often to update fading PWM

// Define PWM state variable values
localparam PWM_INC = 1'b0;
localparam PWM_DEC = 1'b1;

// Color transition states (6 transitions for full HSV wheel)
localparam TRANS_RED_TO_YELLOW  = 3'b000;  // 0°-60°:
localparam TRANS_YELLOW_TO_GREEN = 3'b001;  // 60°-120°:
localparam TRANS_GREEN_TO_CYAN   = 3'b010;  // 120°-180°:
localparam TRANS_CYAN_TO_BLUE    = 3'b011;  // 180°-240°:
localparam TRANS_BLUE_TO_MAGENTA = 3'b100;  // 240°-300°:
localparam TRANS_MAGENTA_TO_RED  = 3'b101;  // 300°-360°:

// State variables
logic [2:0] color_transition_state = TRANS_RED_TO_YELLOW;

// Timing variables
logic [31:0] color_counter = 0;
logic [31:0] fade_counter = 0;
logic time_to_next_color = 1'b0;
logic time_to_fade_step = 1'b0;

// PWM value and counters
logic [$clog2(PWM_INTERVAL) - 1:0] red_pwm_value = PWM_INTERVAL - 1;    // Start at 100%
logic [$clog2(PWM_INTERVAL) - 1:0] green_pwm_value = 0;                 // Start at 0%
logic [$clog2(PWM_INTERVAL) - 1:0] blue_pwm_value = 0;                  // Start at 0%
logic [$clog2(PWM_INTERVAL) - 1:0] pwm_counter = 0;

// Fade control variables
logic [$clog2(FADE_STEPS) - 1:0] fade_step_count = 0;

// Initialize PWM values
initial begin
    red_pwm_value = PWM_INTERVAL - 1;    // Red starts at 100%
    green_pwm_value = 0;                 // Green starts at 0%
    blue_pwm_value = 0;                  // Blue starts at 0%
end

// Counter for color transitions (every COLOR_DURATION cycles = 166ms)
always_ff @(posedge clk) begin
    if (color_counter >= COLOR_DURATION - 1) begin
        color_counter <= 0;
        time_to_next_color <= 1'b1;
    end else begin
        color_counter <= color_counter + 1;
        time_to_next_color <= 1'b0;
    end
end

// Counter for fade steps (smooth PWM transitions within each color segment)
always_ff @(posedge clk) begin
    if (fade_counter >= FADE_INTERVAL - 1) begin
        fade_counter <= 0;
        time_to_fade_step <= 1'b1;
    end else begin
        fade_counter <= fade_counter + 1;
        time_to_fade_step <= 1'b0;
    end
end

// Color transition state machine - sets up which color will fade
always_ff @(posedge clk) begin
    if (time_to_next_color) begin
        // Reset fade step counter for new transition
        fade_step_count <= 0;
        
        // Move to next color state
        if (color_transition_state == TRANS_MAGENTA_TO_RED)
            color_transition_state <= TRANS_RED_TO_YELLOW;
        else
            color_transition_state <= color_transition_state + 1;
    end
end

// Combined PWM control logic
always_ff @(posedge clk) begin
    if (time_to_next_color) begin
        // Set initial values for new color segment
        case (color_transition_state)
            TRANS_MAGENTA_TO_RED: begin // About to enter TRANS_RED_TO_YELLOW
                red_pwm_value <= PWM_INTERVAL - 1;   // Red stays ON
                green_pwm_value <= 0;                // Green starts at 0% for fade up
                blue_pwm_value <= 0;                 // Blue stays OFF
            end
            TRANS_RED_TO_YELLOW: begin // About to enter TRANS_YELLOW_TO_GREEN
                red_pwm_value <= PWM_INTERVAL - 1;  // Red stays ON
                green_pwm_value <= PWM_INTERVAL - 1; // Green starts at 100% for fade down
                blue_pwm_value <= 0;                 // Blue stays OFF
            end
            TRANS_YELLOW_TO_GREEN: begin // About to enter TRANS_GREEN_TO_CYAN
                red_pwm_value <= 0;                  // Red stays OFF
                green_pwm_value <= PWM_INTERVAL - 1; // Green stays ON
                blue_pwm_value <= 0;                 // Blue starts at 0% for fade up
            end
            TRANS_GREEN_TO_CYAN: begin // About to enter TRANS_CYAN_TO_BLUE
                red_pwm_value <= 0;                  // Red stays OFF
                green_pwm_value <= PWM_INTERVAL - 1; // Green starts at 100% for fade down
                blue_pwm_value <= PWM_INTERVAL - 1;  // Blue stays ON
            end
            TRANS_CYAN_TO_BLUE: begin // About to enter TRANS_BLUE_TO_MAGENTA
                red_pwm_value <= 0;                  // Red starts at 0% for fade up
                green_pwm_value <= 0;                // Green stays OFF
                blue_pwm_value <= PWM_INTERVAL - 1;  // Blue stays ON
            end
            TRANS_BLUE_TO_MAGENTA: begin // About to enter TRANS_MAGENTA_TO_RED
                red_pwm_value <= PWM_INTERVAL - 1;   // Red stays ON
                green_pwm_value <= 0;                // Green stays OFF
                blue_pwm_value <= PWM_INTERVAL - 1;  // Blue starts at 100% for fade down
            end
        endcase
    end
    else if (time_to_fade_step && fade_step_count < FADE_STEPS - 1) begin
        // Update fading PWM values
        fade_step_count <= fade_step_count + 1;
        
        case (color_transition_state)
            TRANS_RED_TO_YELLOW: begin
                // Green fading 0%→100%
                green_pwm_value <= (fade_step_count * PWM_INTERVAL) / FADE_STEPS;
            end
            TRANS_YELLOW_TO_GREEN: begin
                // Red fading 100%→0%
                red_pwm_value <= PWM_INTERVAL - 1 - (fade_step_count * PWM_INTERVAL) / FADE_STEPS;
            end
            TRANS_GREEN_TO_CYAN: begin
                // Blue fading 0%→100%
                blue_pwm_value <= (fade_step_count * PWM_INTERVAL) / FADE_STEPS;
            end
            TRANS_CYAN_TO_BLUE: begin
                // Green fading 100%→0%
                green_pwm_value <= PWM_INTERVAL - 1 - (fade_step_count * PWM_INTERVAL) / FADE_STEPS;
            end
            TRANS_BLUE_TO_MAGENTA: begin
                // Red fading 0%→100%
                red_pwm_value <= (fade_step_count * PWM_INTERVAL) / FADE_STEPS;
            end
            TRANS_MAGENTA_TO_RED: begin
                // Blue fading 100%→0%
                blue_pwm_value <= PWM_INTERVAL - 1 - (fade_step_count * PWM_INTERVAL) / FADE_STEPS;
            end
        endcase
    end
end

// PWM counter for generating PWM signals
always_ff @(posedge clk) begin
    if (pwm_counter >= PWM_INTERVAL - 1)
        pwm_counter <= 0;
    else
        pwm_counter <= pwm_counter + 1;
end

// PWM generation function
function logic generate_pwm(input logic [$clog2(PWM_INTERVAL) - 1:0] duty_cycle);
    generate_pwm = (pwm_counter < duty_cycle) ? 1'b0 : 1'b1;  // Inverted logic: 0=ON, 1=OFF
endfunction

// RGB LED control - directly use the PWM values set at color boundaries
always_comb begin
    RGB_R = generate_pwm(red_pwm_value);
    RGB_G = generate_pwm(green_pwm_value);
    RGB_B = generate_pwm(blue_pwm_value);
end

endmodule