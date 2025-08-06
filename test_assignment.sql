-- AGENT ASSIGNMENT TEST WITH FULL DATABASE

SELECT '=== AGENT ASSIGNMENT ALGORITHM - FULL DATABASE TEST ===' as info;

-- Test scenario: Customer wants Mars destination, prefers Phone Call, Organic lead
WITH 
customer_request AS (
    SELECT 
        'Sarah Johnson' as customer_name,
        'Phone Call' as communication_method,
        'Organic' as lead_source,
        'Mars' as destination,
        'Dallas-Fort Worth Launch Complex' as launch_location
),

agent_base_metrics AS (
    SELECT 
        sta.AgentID,
        sta.FirstName || ' ' || sta.LastName as agent_name,
        sta.DepartmentName,
        sta.AverageCustomerServiceRating,
        sta.YearsOfService,
        COUNT(ah.AssignmentID) as total_assignments,
        COUNT(CASE WHEN b.BookingStatus = 'Confirmed' THEN 1 END) as confirmed_bookings,
        COALESCE(
            COUNT(CASE WHEN b.BookingStatus = 'Confirmed' THEN 1 END) * 100.0 / 
            NULLIF(COUNT(ah.AssignmentID), 0), 
            0
        ) as conversion_rate,
        COALESCE(
            AVG(CASE WHEN b.BookingStatus = 'Confirmed' THEN b.TotalRevenue END), 
            0
        ) as avg_revenue_per_booking
    FROM space_travel_agents sta
    LEFT JOIN assignment_history ah ON sta.AgentID = ah.AgentID
    LEFT JOIN bookings b ON ah.AssignmentID = b.AssignmentID
    GROUP BY sta.AgentID, sta.FirstName, sta.LastName, sta.DepartmentName, 
             sta.AverageCustomerServiceRating, sta.YearsOfService
),

-- Calculate specialization bonuses with full dataset
specialization_bonuses AS (
    SELECT 
        abm.*,
        cr.communication_method,
        cr.lead_source,
        cr.destination,
        
        -- Mars destination experience bonus (actual performance with Mars bookings)
        COALESCE(
            (SELECT COUNT(CASE WHEN b.BookingStatus = 'Confirmed' THEN 1 END) * 100.0 / 
                    NULLIF(COUNT(*), 0)
             FROM assignment_history ah2 
             LEFT JOIN bookings b ON ah2.AssignmentID = b.AssignmentID
             WHERE ah2.AgentID = abm.AgentID AND b.Destination = 'Mars'), 
            0
        ) * 0.25 as destination_bonus,
        
        -- Phone call communication bonus
        COALESCE(
            (SELECT COUNT(CASE WHEN b.BookingStatus = 'Confirmed' THEN 1 END) * 100.0 / 
                    NULLIF(COUNT(*), 0)
             FROM assignment_history ah2 
             LEFT JOIN bookings b ON ah2.AssignmentID = b.AssignmentID
             WHERE ah2.AgentID = abm.AgentID AND ah2.CommunicationMethod = 'Phone Call'), 
            0
        ) * 0.2 as communication_bonus,
        
        -- Organic lead source bonus
        COALESCE(
            (SELECT COUNT(CASE WHEN b.BookingStatus = 'Confirmed' THEN 1 END) * 100.0 / 
                    NULLIF(COUNT(*), 0)
             FROM assignment_history ah2 
             LEFT JOIN bookings b ON ah2.AssignmentID = b.AssignmentID
             WHERE ah2.AgentID = abm.AgentID AND ah2.LeadSource = 'Organic'), 
            0
        ) * 0.15 as lead_source_bonus,
        
        -- Department-Mars matching bonus (based on actual department performance)
        CASE 
            WHEN abm.DepartmentName = 'Premium Bookings' THEN 15  -- 89.66% Mars conversion
            WHEN abm.DepartmentName = 'Luxury Voyages' THEN 12    -- 80% Mars conversion
            WHEN abm.DepartmentName = 'Interplanetary Sales' THEN 8  -- 75.61% Mars conversion
            ELSE 0
        END as dept_match_bonus
        
    FROM agent_base_metrics abm
    CROSS JOIN customer_request cr
    WHERE abm.total_assignments >= 5  -- Agents with substantial experience
),

-- Calculate final scores with full dataset insights
final_scores AS (
    SELECT 
        *,
        -- Base scoring components
        (conversion_rate * 0.4) as conversion_score,
        (AverageCustomerServiceRating / 5.0 * 100 * 0.25) as satisfaction_score,
        (CASE 
            WHEN avg_revenue_per_booking > 0 THEN 
                (avg_revenue_per_booking / 200000.0 * 100 * 0.25)  -- Normalize to ~200K max
            ELSE 0 
        END) as revenue_score,
        (YearsOfService / 20.0 * 100 * 0.1) as experience_score,
        
        -- Total score calculation
        (conversion_rate * 0.4) + 
        (AverageCustomerServiceRating / 5.0 * 100 * 0.25) + 
        (CASE 
            WHEN avg_revenue_per_booking > 0 THEN 
                (avg_revenue_per_booking / 200000.0 * 100 * 0.25)
            ELSE 0 
        END) + 
        (YearsOfService / 20.0 * 100 * 0.1) +
        destination_bonus + communication_bonus + lead_source_bonus + dept_match_bonus as total_score
        
    FROM specialization_bonuses
)

-- Final ranked recommendation with full database insights
SELECT 
    ROW_NUMBER() OVER (ORDER BY total_score DESC) as rank,
    AgentID,
    agent_name,
    DepartmentName,
    ROUND(total_score, 2) as score,
    ROUND(conversion_rate, 1) || '%' as conversion_rate,
    '$' || CAST(ROUND(avg_revenue_per_booking, 0) AS TEXT) as avg_revenue,
    AverageCustomerServiceRating as rating,
    total_assignments as experience,
    ROUND(destination_bonus, 1) as mars_bonus,
    ROUND(communication_bonus, 1) as phone_bonus,
    ROUND(lead_source_bonus, 1) as organic_bonus,
    CASE 
        WHEN destination_bonus > 20 AND communication_bonus > 15 THEN 
            'PERFECT MATCH: Excellent Mars + Phone track record'
        WHEN destination_bonus > 20 THEN 
            'MARS SPECIALIST: Outstanding Mars destination success'
        WHEN communication_bonus > 15 THEN 
            'PHONE EXPERT: Superior phone customer conversion'
        WHEN conversion_rate >= 75 AND AverageCustomerServiceRating >= 4.5 THEN 
            'TOP PERFORMER: High conversion + excellent ratings'
        WHEN conversion_rate >= 75 THEN 
            'HIGH CONVERTER: ' || ROUND(conversion_rate, 1) || '% success rate'
        WHEN AverageCustomerServiceRating >= 4.7 THEN 
            'CUSTOMER FAVORITE: ' || AverageCustomerServiceRating || '/5.0 rating'
        ELSE 
            'SOLID CHOICE: Well-rounded performance'
    END as recommendation_reason
FROM final_scores
ORDER BY total_score DESC
LIMIT 8;
