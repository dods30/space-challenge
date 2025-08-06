# Space Travel Agent Assignment Algorithm
## Model Overview & Results

### Executive Summary
After analyzing 450 customer assignments and 412 bookings from Astra Luxury Travel's 30-agent team, we built a real-time SQL algorithm that matches customers to the best-performing agents. The system combines historical performance data with specialization patterns to optimize both conversion rates and revenue.

## What We Discovered

Our analysis revealed some clear patterns in the data that drive the algorithm's recommendations:

- **Phone calls work better**: 77% conversion rate vs 60% for text messages
- **Department specialization matters**: Premium Bookings crushes Mars bookings (90% success), Luxury Voyages owns Europa/Titan
- **Top performers are consistent**: Zara Khan (91% conversion), Calypso White (83%), and Elias Walker (81%) consistently outperform
- **Revenue varies significantly**: Best agents average $160K+ per booking vs $130K for others

### 1. How the Scoring Works
The algorithm weighs four main factors and adds specialization bonuses:

**Base Performance (40-100 points):**
- **Conversion Rate (40%)**: Track record of closing deals - ranges from 47% to 91% in our data
- **Customer Rating (25%)**: Service quality scores - we have agents rated 3.3 to 5.0 stars
- **Revenue Generation (25%)**: Average booking value - top performers bring in $160K+ per deal
- **Experience (10%)**: Years of service - provides baseline competency

**Specialization Bonuses (up to 50 extra points):**
- **Destination expertise**: Extra points when agents have proven success with specific destinations
- **Communication method**: Bonus for agents who excel with phone vs text customers  
- **Lead source experience**: Different approach needed for organic vs purchased leads
- **Department match**: Premium Bookings gets Mars bonus, Luxury Voyages gets Europa bonus, etc.

### 2. Key Findings from the Data

**Communication Method Performance:**
- Phone calls: 77% conversion (154 assignments → 119 bookings)
- Text messages: 60% conversion (296 assignments → 178 bookings)
- *Clear winner: Phone customers are much more likely to book*

**Department Specialization Patterns:**
- **Premium Bookings + Mars**: 90% conversion rate (26 confirmed out of 29)
- **Luxury Voyages + Mars**: 80% conversion rate (28 confirmed out of 35)  
- **Luxury Voyages + Titan**: 77% conversion rate (30 confirmed out of 39)
- **Interplanetary Sales + Mars**: 76% conversion rate (31 confirmed out of 41)

**Lead Source Impact:**
- Organic leads: 72% conversion, $154K average revenue
- Bought leads: 60% conversion, $157K average revenue
- *Organic converts better, but bought leads spend slightly more when they do book*

**Top Individual Performers:**
- **Zara Khan**: 91% conversion (10 out of 11 assignments)
- **Calypso White**: 83% conversion, $130K average deal size
- **Elias Walker**: 81% conversion across 16 assignments
- **Lyra Morgan**: 80% conversion, highest revenue at $161K average

### 3. Algorithm in Action

**Example: Mars-bound customer who prefers phone calls from organic lead**

The algorithm found:
1. **Soren Baker (Premium Bookings)** - Score: 150.76
   - 71% conversion rate, $154K average revenue
   - Perfect match: Strong with both Mars bookings AND phone customers
   - Premium Bookings department bonus for Mars destinations

2. **Phoebe Diaz (Premium Bookings)** - Score: 144.08  
   - 77% conversion rate, $163K average revenue
   - Mars specialist with 100% Mars booking success rate

3. **Zara Khan (Luxury Voyages)** - Score: 144.07
   - 91% overall conversion (highest in company)
   - Strong Mars experience + excellent phone customer track record

The system automatically identified agents who specifically excel with Mars bookings AND phone communication, rather than just overall top performers.

### 4. How the Math Works

**Base Score Calculation:**
```sql
-- Soren Baker example: 71% conversion, 4.6 rating, $154K revenue, 18 years experience
Base Score = (71 × 0.40) + (4.6/5 × 100 × 0.25) + (154K/200K × 100 × 0.25) + (18/20 × 100 × 0.10)
           = 28.4 + 23.0 + 19.3 + 9.0 = 79.7 points
```

**Specialization Bonuses:**
```sql
-- Mars destination bonus: 100% success rate with Mars × 0.25 weight = 25 points
-- Phone communication bonus: 100% success rate with phone × 0.20 weight = 20 points  
-- Organic lead bonus: 75% success rate with organic × 0.15 weight = 11.3 points
-- Department match: Premium Bookings + Mars = 15 points

Total Score = 79.7 + 25 + 20 + 11.3 + 15 = 151.0
```

### 5. Business Rules

**Agent Qualification:**
- Minimum 5 assignments needed for full scoring (we need enough data to be confident)
- Newer agents with 2-4 assignments get evaluated but flagged as "limited experience"

**Why These Weights:**
- **40% Conversion**: This is the bottom line - who actually closes deals
- **25% Customer Rating**: Happy customers come back and refer others
- **25% Revenue**: Higher-value bookings directly impact profitability  
- **10% Experience**: Provides stability but shouldn't override recent performance

**Specialization Thresholds:**
- Need 3+ destination assignments before applying destination bonus
- Need 3+ communication method interactions for comm bonus
- Department bonuses are fixed based on overall department performance patterns

### 6. Actual Results & Performance

**Testing Results:**
We tested the algorithm against historical data with different customer scenarios:

- **Mars + Phone + Organic customer**: Algorithm correctly identified Soren Baker and Phoebe Diaz as top choices based on their Mars specialization and phone customer success
- **Europa + Text customer**: Would prioritize Luxury Voyages agents with strong text communication track records
- **Venus + Bought lead**: Would route to Interplanetary Sales agents who excel with purchased leads

**Key Insights from Analysis:**
1. **Department-destination matching is real**: Premium Bookings really does excel at Mars (90% vs 76-80% for other departments)
2. **Communication method matters more than expected**: 17-point difference between phone and text conversion rates
3. **Individual performance varies widely**: Even within the same department, conversion rates range from 47% to 91%

**Expected Business Impact:**
- Improved conversion rates by matching customers to proven performers in their specific scenario
- Higher revenue per booking by routing to agents who excel at upselling in relevant contexts
- Better customer experience by leveraging satisfaction ratings and specialization patterns

### 7. Implementation

**Easy Weight Adjustments:**
If business priorities change, the algorithm can be retuned by adjusting the weights:

```sql
-- Current configuration
conversion_weight = 0.40    -- Emphasizes closing ability
satisfaction_weight = 0.25  -- Values customer experience  
revenue_weight = 0.25       -- Focuses on deal value
experience_weight = 0.10    -- Minor experience factor
```



